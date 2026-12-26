# frozen_string_literal: true

module ::DiscourseCosmeticsStore
  module Workflows
    # Executor only: every decision (who, how much, when) is configured in the
    # workflow. The node moves Orbs and reports what actually happened.
    class AdjustOrbs < ::DiscourseWorkflows::NodeType
      OPERATIONS = %w[debit credit].freeze
      INSUFFICIENT_BALANCE_POLICIES = %w[clamp_to_zero allow_debt].freeze
      STATUSES = %w[applied skipped_duplicate skipped_zero_balance].freeze
      MAX_IDEMPOTENCY_KEY_LENGTH = 190

      OUTPUT_SCHEMA = {
        "$schema" => ::DiscourseWorkflows::Schema::DRAFT_URI,
        "type" => "object",
        "properties" => {
          "user_id" => {
            "type" => "integer",
          },
          "status" => {
            "type" => "string",
            "enum" => STATUSES,
          },
          "actual_amount" => {
            "type" => "integer",
          },
          "balance_before" => {
            "type" => "integer",
          },
          "balance_after" => {
            "type" => "integer",
          },
          "debt_before" => {
            "type" => "integer",
          },
          "debt_after" => {
            "type" => "integer",
          },
          "ledger_entry_id" => {
            "type" => "integer",
          },
          "idempotency_key" => {
            "type" => "string",
          },
        },
      }.freeze

      description(
        name: "action:cosmetics_store_adjust_orbs",
        version: "1.0",
        defaults: {
          icon: "coins",
          color: "orange",
        },
        group: "discourse_actions",
        capabilities: {
          run_scope: "per_item",
        },
        output_contracts: [{ schema: OUTPUT_SCHEMA }],
        properties: {
          user_id: {
            type: :string,
            required: true,
            ui: {
              expression: true,
            },
          },
          operation: {
            type: :options,
            required: true,
            default: "debit",
            options: OPERATIONS,
          },
          amount: {
            type: :string,
            required: true,
            ui: {
              expression: true,
            },
          },
          insufficient_balance_policy: {
            type: :options,
            required: true,
            default: "clamp_to_zero",
            options: INSUFFICIENT_BALANCE_POLICIES,
          },
          idempotency_key: {
            type: :string,
            required: true,
            ui: {
              expression: true,
            },
          },
          reason: {
            type: :string,
            required: false,
            ui: {
              control: :textarea,
              expression: true,
            },
          },
          reference_type: {
            type: :string,
            required: false,
            ui: {
              expression: true,
            },
          },
          reference_id: {
            type: :string,
            required: false,
            ui: {
              expression: true,
            },
          },
        },
      )

      def execute(exec_ctx)
        items =
          exec_ctx.input_items.map.with_index do |_item, item_index|
            config = {
              "user_id" => exec_ctx.get_node_parameter("user_id", item_index),
              "operation" =>
                exec_ctx.get_node_parameter("operation", item_index, default: "debit"),
              "amount" => exec_ctx.get_node_parameter("amount", item_index),
              "insufficient_balance_policy" =>
                exec_ctx.get_node_parameter(
                  "insufficient_balance_policy",
                  item_index,
                  default: "clamp_to_zero",
                ),
              "idempotency_key" => exec_ctx.get_node_parameter("idempotency_key", item_index),
              "reason" => exec_ctx.get_node_parameter("reason", item_index),
              "reference_type" => exec_ctx.get_node_parameter("reference_type", item_index),
              "reference_id" => exec_ctx.get_node_parameter("reference_id", item_index),
            }

            wrap(process(user_id_param(config, item_index), config, item_index))
          end

        [items]
      end

      private

      def process(user_id, config, item_index)
        unless SiteSetting.discourse_cosmetics_store_enabled
          raise_node_error!(
            I18n.t("discourse_cosmetics_store.errors.store_unavailable"),
            item_index:,
          )
        end

        user = ::User.find_by(id: user_id)
        if user.nil?
          raise_node_error!(
            I18n.t("discourse_cosmetics_store.errors.workflow_user_missing", user_id: user_id),
            item_index:,
          )
        end

        operation = config["operation"].to_s
        if OPERATIONS.exclude?(operation)
          raise_node_error!(
            I18n.t(
              "discourse_cosmetics_store.errors.workflow_invalid_operation",
              operations: OPERATIONS.join(", "),
            ),
            item_index:,
          )
        end

        amount = positive_integer(config["amount"])
        if amount.nil?
          raise_node_error!(
            I18n.t(
              "discourse_cosmetics_store.errors.workflow_invalid_amount",
              value: config["amount"].inspect,
            ),
            item_index:,
          )
        end

        policy = config["insufficient_balance_policy"].to_s.presence || "clamp_to_zero"
        if INSUFFICIENT_BALANCE_POLICIES.exclude?(policy)
          raise_node_error!(
            I18n.t(
              "discourse_cosmetics_store.errors.workflow_invalid_policy",
              policies: INSUFFICIENT_BALANCE_POLICIES.join(", "),
            ),
            item_index:,
          )
        end

        idempotency_key = config["idempotency_key"].to_s.strip
        if idempotency_key.blank?
          raise_node_error!(
            I18n.t("discourse_cosmetics_store.errors.workflow_idempotency_required"),
            item_index:,
          )
        end
        if idempotency_key.length > MAX_IDEMPOTENCY_KEY_LENGTH
          raise_node_error!(
            I18n.t(
              "discourse_cosmetics_store.errors.workflow_idempotency_too_long",
              max: MAX_IDEMPOTENCY_KEY_LENGTH,
            ),
            item_index:,
          )
        end

        reference_id = nil
        raw_reference_id = config["reference_id"].to_s.strip
        if raw_reference_id.present?
          reference_id = Integer(raw_reference_id, exception: false)
          if reference_id.nil?
            raise_node_error!(
              I18n.t(
                "discourse_cosmetics_store.errors.workflow_invalid_reference_id",
                value: config["reference_id"].inspect,
              ),
              item_index:,
            )
          end
        end

        begin
          result =
            if operation == "credit"
              ::DiscourseCosmeticsStore::WalletService.credit_with_result!(
                user: user,
                amount: amount,
                entry_type: "workflow_credit",
                idempotency_key: idempotency_key,
                reason: config["reason"].to_s.presence,
                reference_type: config["reference_type"].to_s.presence || "workflow_adjustment",
                reference_id: reference_id,
              )
            else
              ::DiscourseCosmeticsStore::WalletService.penalize_with_result!(
                user: user,
                amount: amount,
                idempotency_key: idempotency_key,
                reason: config["reason"].to_s.presence,
                allow_debt: policy == "allow_debt",
                reference_type: config["reference_type"].to_s.presence,
                reference_id: reference_id,
              )
            end
        rescue ArgumentError,
               ActiveRecord::RecordInvalid,
               ActiveRecord::RecordNotUnique,
               ::DiscourseCosmeticsStore::WalletService::IdempotencyConflict,
               ::DiscourseCosmeticsStore::WalletService::InsufficientBalance => e
          raise_node_error!(e.message, item_index:)
        end

        entry = result[:entry]
        if entry.nil?
          raise_node_error!(
            I18n.t("discourse_cosmetics_store.errors.workflow_entry_missing", key: idempotency_key),
            item_index:,
          )
        end

        balance_before = result[:balance_before].to_i
        debt_before = result[:debt_before].to_i
        balance_after = result[:balance_after].to_i
        debt_after = result[:debt_after].to_i
        net_change = (balance_after - balance_before) + (debt_before - debt_after)
        actual_amount = operation == "debit" ? -net_change : net_change

        status =
          if !result[:created]
            "skipped_duplicate"
          elsif operation == "debit" && policy == "clamp_to_zero" && actual_amount.zero?
            "skipped_zero_balance"
          else
            "applied"
          end

        if status == "applied" && operation == "debit" && actual_amount.positive?
          ::DiscourseCosmeticsStore::PenaltyNotification.deliver(
            user: user,
            amount: actual_amount,
            reason: config["reason"].presence || "违反社区规则",
            balance_after: balance_after,
            idempotency_key: idempotency_key,
          )
        end

        {
          user_id: user.id,
          status: status,
          actual_amount: actual_amount,
          balance_before: balance_before,
          balance_after: balance_after,
          debt_before: debt_before,
          debt_after: debt_after,
          ledger_entry_id: entry.id,
          idempotency_key: idempotency_key,
        }
      end

      def user_id_param(config, item_index)
        value = config["user_id"].to_s.strip
        id = Integer(value, exception: false)
        if id.nil? || id.negative?
          raise_node_error!(
            I18n.t("discourse_cosmetics_store.errors.workflow_invalid_user_id", value: value.inspect),
            item_index:,
          )
        end

        id
      end

      def positive_integer(value)
        number = Integer(value.to_s.strip, exception: false)
        number if number&.positive?
      end
    end
  end
end
