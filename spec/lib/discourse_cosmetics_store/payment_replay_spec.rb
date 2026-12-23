# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::PaymentEventService do
  it "processes a provider event only once" do
    calls = 0
    event = {
      provider: "stripe",
      external_id: "evt_spec_replay_1",
      raw_body: '{"id":"evt_spec_replay_1"}',
    }

    expect(described_class.process!(**event) { calls += 1 }).to eq(:processed)
    expect(described_class.process!(**event) { calls += 1 }).to eq(:duplicate)
    expect(calls).to eq(1)
  end

  it "rejects the same provider event id with a different payload" do
    described_class.process!(
      provider: "stripe",
      external_id: "evt_spec_replay_2",
      raw_body: '{"id":"evt_spec_replay_2"}',
    ) { nil }

    expect do
      described_class.process!(
        provider: "stripe",
        external_id: "evt_spec_replay_2",
        raw_body: '{"id":"evt_spec_replay_2","tampered":true}',
      ) { nil }
    end.to raise_error(DiscourseCosmeticsStore::PaymentEventService::PayloadMismatch)
  end
end