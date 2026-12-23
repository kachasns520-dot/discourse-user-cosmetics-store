# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::WalletService do
  fab!(:user)

  before do
    SiteSetting.discourse_cosmetics_store_starting_balance = 100
  end

  it "records a refund as debt when the credited Orbs were already spent" do
    wallet = described_class.fetch(user)
    described_class.debit!(
      user: user,
      amount: 80,
      entry_type: "purchase",
      idempotency_key: "spec:spend:#{user.id}",
    )
    described_class.refund_debit!(
      user: user,
      amount: 100,
      idempotency_key: "spec:refund:#{user.id}",
    )

    wallet.reload
    expect(wallet.balance).to eq(0)
    expect(wallet.debt).to eq(80)
    expect(wallet.lifetime_spent).to eq(180)
  end
end