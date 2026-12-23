# frozen_string_literal: true

RSpec.describe "Store base dependency" do
  fab!(:user)

  before do
    enable_current_plugin
    SiteSetting.discourse_cosmetics_store_enabled = true
  end

  it "returns 503 when the base cosmetics contract is unavailable" do
    allow(DiscourseCosmeticsStore).to receive(:base_plugin_ready?).and_return(false)

    get "/cosmetics-store.json"

    expect(response.status).to eq(503)
    expect(response.parsed_body["errors"]).to include(
      I18n.t("discourse_cosmetics_store.errors.store_unavailable"),
    )
  end

  it "does not return 503 when the contract is available" do
    allow(DiscourseCosmeticsStore).to receive(:base_plugin_ready?).and_return(true)

    get "/cosmetics-store.json"

    expect(response.status).to eq(200)
  end
end
