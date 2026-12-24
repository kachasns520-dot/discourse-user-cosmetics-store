# frozen_string_literal: true

if defined?(DiscourseWorkflows::NodeType)
  RSpec.describe DiscourseCosmeticsStore::Workflows::AdjustOrbs do
    fab!(:user)

    before do
      SiteSetting.discourse_cosmetics_store_starting_balance = 100
      DiscourseCosmeticsStore.install_notification_types!
    end

    def configuration(overrides = {})
      {
        "user_id" => user.id.to_s,
        "operation" => "debit",
        "amount" => "50",
        "insufficient_balance_policy" => "clamp_to_zero",
        "idempotency_key" => "wf_orbs:spec:#{user.id}",
        "reason" => "Spam review",
        "reference_type" => "Reviewable",
        "reference_id" => "12",
      }.merge(overrides)
    end

    def ledger_entries(entry_type = nil)
      scope = DiscourseCosmeticsStore::LedgerEntry.where(user_id: user.id)
      scope = scope.where(entry_type: entry_type) if entry_type
      scope
    end

    def penalty_notifications
      Notification.where(
        user_id: user.id,
        notification_type: DiscourseCosmeticsStore::PENALTY_NOTIFICATION_TYPE,
      )
    end

    it "is registered with Workflows under the store plugin" do
      plugin = DiscourseWorkflows::Registry.plugin_for(described_class)

      expect(plugin&.directory_name).to eq("discourse-user-cosmetics-store")
    end

    it "debits the wallet and reports the applied amount" do
      result = execute_node(configuration: configuration)

      expect(result["status"]).to eq("applied")
      expect(result["actual_amount"]).to eq(50)
      expect(result["balance_before"]).to eq(100)
      expect(result["balance_after"]).to eq(50)
      expect(result["debt_before"]).to eq(0)
      expect(result["debt_after"]).to eq(0)
      expect(result["idempotency_key"]).to eq("wf_orbs:spec:#{user.id}")
      entry = ledger_entries("penalty").find_by!(idempotency_key: "wf_orbs:spec:#{user.id}")
      expect(result["ledger_entry_id"]).to eq(entry.id)
      expect(entry.reference_type).to eq("Reviewable")
    end

    it "notifies the user about the Orbs it deducted" do
      result = execute_node(configuration: configuration)
      notification = penalty_notifications.first

      expect(result["status"]).to eq("applied")
      expect(notification).to be_present
      expect(notification.notification_type).to eq(
        DiscourseCosmeticsStore::PENALTY_NOTIFICATION_TYPE,
      )
      expect(notification.data_hash).to include(
        "amount" => 50,
        "reason" => "Spam review",
        "balance_after" => 50,
        "idempotency_key" => "wf_orbs:spec:#{user.id}",
      )
    end

    it "does not notify twice when the same penalty is replayed" do
      execute_node(configuration: configuration)
      execute_node(configuration: configuration)

      expect(penalty_notifications.count).to eq(1)
    end

    it "does not notify when the wallet had nothing to deduct" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 0

      execute_node(configuration: configuration)

      expect(penalty_notifications.count).to eq(0)
    end

    it "does not notify when Orbs are credited instead of deducted" do
      execute_node(configuration: configuration("operation" => "credit", "amount" => "25"))

      expect(penalty_notifications.count).to eq(0)
    end

    it "resolves expressions for the user, amount and key" do
      result =
        execute_node(
          configuration:
            configuration(
              "user_id" => "= {{ $json.user_id }}",
              "amount" => "= {{ $json.amount }}",
              "idempotency_key" => "= {{ $json.key }}",
            ),
          item: {
            "json" => {
              "user_id" => user.id,
              "amount" => 40,
              "key" => "wf_orbs:expr:#{user.id}",
            },
          },
        )

      expect(result["status"]).to eq("applied")
      expect(result["actual_amount"]).to eq(40)
      expect(result["idempotency_key"]).to eq("wf_orbs:expr:#{user.id}")
    end

    it "reports a zero-balance skip without raising" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 0

      result = execute_node(configuration: configuration)

      expect(result["status"]).to eq("skipped_zero_balance")
      expect(result["actual_amount"]).to eq(0)
      expect(result["balance_after"]).to eq(0)
      expect(ledger_entries("penalty").first.amount).to eq(0)
    end

    it "does not charge twice for the same idempotency key" do
      execute_node(configuration: configuration)
      result = execute_node(configuration: configuration)

      expect(result["status"]).to eq("skipped_duplicate")
      expect(result["actual_amount"]).to eq(0)
      expect(result["balance_after"]).to eq(50)
      expect(ledger_entries("penalty").count).to eq(1)
    end

    it "credits Orbs through the workflow entry type" do
      result =
        execute_node(
          configuration:
            configuration(
              "operation" => "credit",
              "amount" => "25",
              "reference_type" => nil,
              "reference_id" => nil,
            ),
        )

      entry = ledger_entries("workflow_credit").first

      expect(result["status"]).to eq("applied")
      expect(result["actual_amount"]).to eq(25)
      expect(result["balance_after"]).to eq(125)
      expect(entry.entry_type).to eq("workflow_credit")
      expect(entry.reference_type).to eq("workflow_adjustment")
    end

    it "records debt when the policy allows it" do
      SiteSetting.discourse_cosmetics_store_starting_balance = 20

      result =
        execute_node(
          configuration: configuration("insufficient_balance_policy" => "allow_debt"),
        )

      expect(result["status"]).to eq("applied")
      expect(result["actual_amount"]).to eq(50)
      expect(result["debt_after"]).to eq(30)
    end

    it "fails the item when the user does not exist" do
      expect { execute_node(configuration: configuration("user_id" => "0")) }.to raise_error(
        DiscourseWorkflows::NodeError,
        /User 0 does not exist/,
      )
    end

    it "fails the item when the amount is not a positive whole number" do
      expect { execute_node(configuration: configuration("amount" => "0")) }.to raise_error(
        DiscourseWorkflows::NodeError,
        /Amount must be a positive whole number/,
      )
    end

    it "fails the item when the idempotency key is blank" do
      expect { execute_node(configuration: configuration("idempotency_key" => "")) }.to raise_error(
        DiscourseWorkflows::NodeError,
        /Idempotency key is required/,
      )
    end
  end
end
