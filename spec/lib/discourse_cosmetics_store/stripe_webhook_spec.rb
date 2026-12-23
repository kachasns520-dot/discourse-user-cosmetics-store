# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::PaymentProviders::Stripe do
  let(:body) { '{"id":"evt_spec_stripe","type":"checkout.session.completed"}' }
  let(:timestamp) { Time.now.to_i }
  let(:signature) do
    OpenSSL::HMAC.hexdigest("SHA256", "whsec_spec", "#{timestamp}.#{body}")
  end
  let(:header) { "t=#{timestamp},v1=#{signature}" }

  before do
    SiteSetting.discourse_cosmetics_store_stripe_webhook_secret = "whsec_spec"
  end

  it "accepts a valid Stripe signature" do
    payload = described_class.verify_webhook!(body, header)

    expect(payload["id"]).to eq("evt_spec_stripe")
  end

  it "rejects a tampered body" do
    expect do
      described_class.verify_webhook!("#{body} ", header)
    end.to raise_error(DiscourseCosmeticsStore::PaymentProviders::VerificationError)
  end

  it "rejects an old timestamp" do
    old_timestamp = Time.now.to_i - 400
    old_signature = OpenSSL::HMAC.hexdigest("SHA256", "whsec_spec", "#{old_timestamp}.#{body}")

    expect do
      described_class.verify_webhook!(body, "t=#{old_timestamp},v1=#{old_signature}")
    end.to raise_error(DiscourseCosmeticsStore::PaymentProviders::VerificationError)
  end
end