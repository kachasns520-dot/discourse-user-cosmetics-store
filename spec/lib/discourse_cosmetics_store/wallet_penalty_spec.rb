# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::WalletService do
  fab!(:user)

  before { SiteSetting.discourse_cosmetics_store_starting_balance = 100 }

  def penalty_entries
    DiscourseCosmeticsStore::LedgerEntry.where(user_id: user.id, entry_type: "penalty")
  end

  def idempotency_key(suffix = "1")
    "spec:penalty:#{user.id}:#{suffix}"
  end

  describe ".penalize!" do
    it "debits the full amount when the balance covers it" do
      described_class.penalize!(
        user: user,
        amount: 30,
        idempotency_key: idempotency_key,
        reason: "Spam review",
      )

      wallet = DiscourseCosmeticsStore::Wallet.find_by!(user_id: user.id)
      entry = penalty_entries.find_by!(idempotency_key: idempotency_key)

      expect(wallet.balance).to eq(70)
      expect(wallet.debt).to eq(0)
      expect(wallet.lifetime_spent).to eq(30)
      expect(entry.amount).to eq(-30)
      expect(entry.balance_after).to eq(70)
      expect(entry.debt_after).to eq(0)
      expect(entry.reason).to eq("Spam review")
    end

    it "clamps the debit to the available balance instead of raising" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 20

      described_class.penalize!(user: user, amount: 50, idempotency_key: idempotency_key)

      wallet = DiscourseCosmeticsStore::Wallet.find_by!(user_id: user.id)
      entry = penalty_entries.find_by!(idempotency_key: idempotency_key)

      expect(wallet.balance).to eq(0)
      expect(wallet.debt).to eq(0)
      expect(wallet.lifetime_spent).to eq(20)
      expect(entry.amount).to eq(-20)
      expect(entry.balance_after).to eq(0)
      expect(entry.debt_delta).to eq(0)
      expect(entry.debt_after).to eq(0)
    end

    it "writes a zero-amount ledger entry when the wallet is already empty" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 0

      wallet =
        described_class.penalize!(user: user, amount: 50, idempotency_key: idempotency_key)
      entry = penalty_entries.find_by!(idempotency_key: idempotency_key)

      expect(wallet.reload.balance).to eq(0)
      expect(wallet.debt).to eq(0)
      expect(entry.amount).to eq(0)
      expect(entry.balance_after).to eq(0)
      expect(entry.debt_after).to eq(0)
      expect(entry.debt_delta).to eq(0)
    end

    it "records the uncovered remainder as debt when debt is allowed" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 20

      described_class.penalize!(
        user: user,
        amount: 50,
        idempotency_key: idempotency_key,
        allow_debt: true,
      )

      wallet = DiscourseCosmeticsStore::Wallet.find_by!(user_id: user.id)
      entry = penalty_entries.find_by!(idempotency_key: idempotency_key)

      expect(wallet.balance).to eq(0)
      expect(wallet.debt).to eq(30)
      expect(wallet.lifetime_spent).to eq(50)
      expect(entry.amount).to eq(-20)
      expect(entry.debt_delta).to eq(30)
      expect(entry.debt_after).to eq(30)
    end

    it "charges once per idempotency key" do
      described_class.penalize!(user: user, amount: 30, idempotency_key: idempotency_key)
      described_class.penalize!(user: user, amount: 30, idempotency_key: idempotency_key)

      wallet = DiscourseCosmeticsStore::Wallet.find_by!(user_id: user.id)

      expect(wallet.balance).to eq(70)
      expect(penalty_entries.count).to eq(1)
    end

    it "rejects a non-positive amount" do
      expect {
        described_class.penalize!(user: user, amount: 0, idempotency_key: idempotency_key)
      }.to raise_error(ArgumentError, "amount must be positive")

      expect {
        described_class.penalize!(user: user, amount: -10, idempotency_key: idempotency_key)
      }.to raise_error(ArgumentError, "amount must be positive")

      expect(penalty_entries.count).to eq(0)
    end

    it "keeps lifetime counters in sync with the ledger after a clamped debit" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 20

      described_class.penalize!(user: user, amount: 50, idempotency_key: idempotency_key)
      wallet = DiscourseCosmeticsStore::Wallet.find_by!(user_id: user.id)
      stored_spent = wallet.lifetime_spent

      described_class.recalculate_lifetime!(wallet)

      expect(wallet.reload.lifetime_spent).to eq(stored_spent)
      expect(described_class.reconcile!).to be_empty
    end
  end

  describe ".debit!" do
    it "still raises when the balance is short and no debt is allowed" do
      expect {
        described_class.debit!(
          user: user,
          amount: 150,
          entry_type: "purchase",
          idempotency_key: idempotency_key("purchase"),
        )
      }.to raise_error(DiscourseCosmeticsStore::WalletService::InsufficientBalance)
    end
  end
end
