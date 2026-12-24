# frozen_string_literal: true

require "digest"

module ::DiscourseCosmeticsStore
  class WalletService
    class InsufficientBalance < StandardError; end
    class BalanceLimitExceeded < StandardError; end

    def self.fetch(user)
      wallet = Wallet.find_by(user_id: user.id)
      return wallet if wallet

      Wallet.transaction(requires_new: true) do
        wallet = Wallet.create!(
          user_id: user.id,
          balance: starting_balance,
          lifetime_earned: starting_balance,
          lifetime_spent: 0,
        )

        if starting_balance.positive?
          LedgerEntry.create!(
            wallet_id: wallet.id,
            user_id: user.id,
            amount: starting_balance,
            balance_after: starting_balance,
            entry_type: "starting_balance",
            idempotency_key: "wallet-start:#{user.id}",
            reason: "Starting balance",
          )
        end

        wallet
      end
    rescue ActiveRecord::RecordNotUnique
      Wallet.find_by!(user_id: user.id)
    end

    def self.credit!(user:, amount:, entry_type:, idempotency_key:, reason: nil,
                    reference_type: nil, reference_id: nil, created_by: nil)
      change!(
        user: user,
        amount: amount.to_i.abs,
        entry_type: entry_type,
        idempotency_key: idempotency_key,
        reason: reason,
        reference_type: reference_type,
        reference_id: reference_id,
        created_by: created_by,
      )
    end

    def self.debit!(user:, amount:, entry_type:, idempotency_key:, reason: nil,
                   reference_type: nil, reference_id: nil, created_by: nil)
      change!(
        user: user,
        amount: -amount.to_i.abs,
        entry_type: entry_type,
        idempotency_key: idempotency_key,
        reason: reason,
        reference_type: reference_type,
        reference_id: reference_id,
        created_by: created_by,
      )
    end

    def self.refund_debit!(user:, amount:, idempotency_key:, reason: nil,
                           reference_type: nil, reference_id: nil, created_by: nil)
      change!(
        user: user,
        amount: -amount.to_i.abs,
        entry_type: "refund",
        idempotency_key: idempotency_key,
        reason: reason,
        reference_type: reference_type,
        reference_id: reference_id,
        created_by: created_by,
        allow_debt: true,
      )
    end

    # Penalties never go below zero unless the caller opts into debt: with the
    # default clamp the wallet pays what it has and the rest is forgiven.
    def self.penalize!(user:, amount:, idempotency_key:, reason: nil, allow_debt: false,
                       reference_type: nil, reference_id: nil)
      requested = amount.to_i
      raise ArgumentError, "amount must be positive" unless requested.positive?

      change!(
        user: user,
        amount: -requested,
        entry_type: "penalty",
        idempotency_key: idempotency_key,
        reason: reason,
        reference_type: reference_type,
        reference_id: reference_id,
        allow_debt: allow_debt,
        clamp_to_zero: !allow_debt,
      )
    end

    def self.adjust!(user:, amount:, reason:, created_by:, request_id: nil)
      digest = Digest::SHA256.hexdigest("#{amount.to_i}:#{reason}")[0, 32]
      window = request_id.presence || Time.zone.now.strftime("%Y%m%d%H%M")
      idempotency_key = "admin:#{created_by.id}:#{user.id}:#{digest}:#{window}"[0, 190]
      change!(
        user: user,
        amount: amount.to_i,
        entry_type: "admin_adjustment",
        idempotency_key: idempotency_key,
        reason: reason,
        created_by: created_by,
      )
    end

    def self.change!(user:, amount:, entry_type:, idempotency_key:, reason: nil,
                     reference_type: nil, reference_id: nil, created_by: nil,
                     allow_debt: false, clamp_to_zero: false)
      existing = LedgerEntry.find_by(idempotency_key: idempotency_key)
      return existing.wallet if existing

      requested_amount = amount.to_i

      Wallet.transaction do
        wallet = fetch(user)
        wallet.lock!

        existing = LedgerEntry.find_by(idempotency_key: idempotency_key)
        next existing.wallet if existing

        balance_delta = requested_amount
        debt_delta = 0

        if requested_amount.positive? && wallet.debt.to_i.positive?
          applied_to_debt = [requested_amount, wallet.debt.to_i].min
          balance_delta -= applied_to_debt
          debt_delta = -applied_to_debt
        elsif requested_amount.negative? && (allow_debt || clamp_to_zero)
          requested_debit = requested_amount.abs
          collected = [wallet.balance.to_i, requested_debit].min
          balance_delta = -collected
          debt_delta = allow_debt ? requested_debit - collected : 0
        end

        next_balance = wallet.balance.to_i + balance_delta
        next_debt = wallet.debt.to_i + debt_delta
        raise InsufficientBalance if next_balance.negative? || next_debt.negative?
        raise BalanceLimitExceeded if next_balance > max_balance

        applied_amount = balance_delta.abs + debt_delta.abs

        if entry_type == "refund"
          lifetime_earned = wallet.lifetime_earned.to_i
          lifetime_spent = wallet.lifetime_spent.to_i + applied_amount
        else
          lifetime_earned = wallet.lifetime_earned.to_i + (requested_amount.positive? ? requested_amount : 0)
          lifetime_spent =
            wallet.lifetime_spent.to_i + (requested_amount.negative? ? applied_amount : 0)
        end
        wallet.update!(
          balance: next_balance,
          debt: next_debt,
          lifetime_earned: lifetime_earned,
          lifetime_spent: lifetime_spent,
        )

        LedgerEntry.create!(
          wallet_id: wallet.id,
          user_id: user.id,
          amount: balance_delta,
          balance_after: next_balance,
          debt_delta: debt_delta,
          debt_after: next_debt,
          entry_type: entry_type,
          reference_type: reference_type,
          reference_id: reference_id,
          idempotency_key: idempotency_key,
          reason: reason,
          created_by_id: created_by&.id,
        )

        wallet
      end
    rescue ActiveRecord::RecordNotUnique
      LedgerEntry.find_by!(idempotency_key: idempotency_key).wallet
    end

    def self.recalculate_lifetime!(wallet)
      earned = LedgerEntry.where(wallet_id: wallet.id).sum("GREATEST(amount - debt_delta, 0)")
      spent = LedgerEntry.where(wallet_id: wallet.id).sum("GREATEST(debt_delta - amount, 0)")

      wallet.update_columns(
        lifetime_earned: earned.to_i,
        lifetime_spent: spent.to_i,
        updated_at: Time.zone.now,
      )
      wallet
    end

    def self.reconcile!
      Wallet.find_each.filter_map do |wallet|
        earned = LedgerEntry.where(wallet_id: wallet.id).sum("GREATEST(amount - debt_delta, 0)").to_i
        spent = LedgerEntry.where(wallet_id: wallet.id).sum("GREATEST(debt_delta - amount, 0)").to_i
        next if wallet.lifetime_earned.to_i == earned && wallet.lifetime_spent.to_i == spent

        {
          wallet_id: wallet.id,
          user_id: wallet.user_id,
          lifetime_earned: wallet.lifetime_earned.to_i,
          expected_earned: earned,
          lifetime_spent: wallet.lifetime_spent.to_i,
          expected_spent: spent,
        }
      end
    end

    def self.starting_balance
      SiteSetting.discourse_cosmetics_store_starting_balance.to_i.clamp(0, max_balance)
    end

    def self.max_balance
      SiteSetting.discourse_cosmetics_store_max_balance.to_i.clamp(1_000, 2_000_000_000)
    end
  end
end
