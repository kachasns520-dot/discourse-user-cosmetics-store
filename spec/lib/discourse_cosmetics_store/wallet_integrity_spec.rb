# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::WalletService do
  fab!(:user)
  fab!(:admin)

  before do
    enable_current_plugin
    SiteSetting.discourse_cosmetics_store_starting_balance = 100
  end

  it "recalculates lifetime counters from ledger entries" do
    wallet = DiscourseCosmeticsStore::WalletService.fetch(user)
    DiscourseCosmeticsStore::LedgerEntry.create!(
      wallet: wallet,
      user: user,
      amount: 50,
      balance_after: 150,
      entry_type: "mission_reward",
      idempotency_key: "spec:lifetime:#{user.id}",
      reason: "Bonus",
    )
    wallet.update_columns(lifetime_earned: 0, lifetime_spent: 0)

    DiscourseCosmeticsStore::WalletService.recalculate_lifetime!(wallet)

    expect(wallet.reload.lifetime_earned).to eq(150)
    expect(wallet.lifetime_spent).to eq(0)
  end

  it "deduplicates admin adjustments made in the same minute" do
    wallet = DiscourseCosmeticsStore::WalletService.fetch(user)
    expect(wallet.balance).to eq(100)

    freeze_time(Time.zone.parse("2026-12-23 12:00:00")) do
      expect do
        DiscourseCosmeticsStore::WalletService.adjust!(
          user: user,
          amount: 10,
          reason: "Goodwill",
          created_by: admin,
        )
      end.to change(DiscourseCosmeticsStore::LedgerEntry, :count).by(1)

      expect do
        DiscourseCosmeticsStore::WalletService.adjust!(
          user: user,
          amount: 10,
          reason: "Goodwill",
          created_by: admin,
        )
      end.not_to change(DiscourseCosmeticsStore::LedgerEntry, :count)
    end
  end

  it "keeps ledger entries read-only after creation" do
    wallet = DiscourseCosmeticsStore::WalletService.fetch(user)
    entry = DiscourseCosmeticsStore::LedgerEntry.find_by!(wallet_id: wallet.id)

    expect { entry.update!(reason: "changed") }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it "reduces lifetime_spent on a refund credit and keeps recalculation consistent" do
    wallet = DiscourseCosmeticsStore::WalletService.fetch(user)
    DiscourseCosmeticsStore::WalletService.debit!(
      user: user,
      amount: 25,
      entry_type: "purchase",
      idempotency_key: "spec:refund:buy:#{user.id}",
    )
    expect(wallet.reload.lifetime_spent).to eq(25)

    DiscourseCosmeticsStore::WalletService.credit!(
      user: user,
      amount: 25,
      entry_type: "refund",
      idempotency_key: "spec:refund:credit:#{user.id}",
    )
    wallet.reload
    expect(wallet.balance).to eq(100)
    expect(wallet.lifetime_spent).to eq(0)

    DiscourseCosmeticsStore::WalletService.recalculate_lifetime!(wallet)
    expect(wallet.reload.lifetime_spent).to eq(0)
  end

  it "reduces lifetime_spent when a refund pays down debt" do
    wallet = DiscourseCosmeticsStore::WalletService.fetch(user)
    DiscourseCosmeticsStore::WalletService.penalize!(
      user: user,
      amount: 125,
      idempotency_key: "spec:refund:debt:#{user.id}",
      allow_debt: true,
    )
    wallet.reload
    expect(wallet.balance).to eq(0)
    expect(wallet.debt).to eq(25)
    expect(wallet.lifetime_spent).to eq(125)

    DiscourseCosmeticsStore::WalletService.credit!(
      user: user,
      amount: 25,
      entry_type: "refund",
      idempotency_key: "spec:refund:debt-refund:#{user.id}",
    )
    wallet.reload
    expect(wallet.balance).to eq(0)
    expect(wallet.debt).to eq(0)
    expect(wallet.lifetime_spent).to eq(100)

    DiscourseCosmeticsStore::WalletService.recalculate_lifetime!(wallet)
    expect(wallet.reload.lifetime_spent).to eq(100)
  end

  it "rejects reusing an idempotency key for another user" do
    other_user = Fabricate(:user)
    key = "spec:cross-user:#{user.id}"
    DiscourseCosmeticsStore::WalletService.credit!(
      user: user,
      amount: 10,
      entry_type: "mission_reward",
      idempotency_key: key,
    )

    expect do
      DiscourseCosmeticsStore::WalletService.credit!(
        user: other_user,
        amount: 10,
        entry_type: "mission_reward",
        idempotency_key: key,
      )
    end.to raise_error(DiscourseCosmeticsStore::WalletService::IdempotencyConflict)
  end
end
