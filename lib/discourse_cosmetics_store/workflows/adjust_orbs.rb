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
        user = ::User.find_by(id: user_id)
        raise_node_error!("User #{user_id} does not exist", item_index:) if user.nil?

        operation = config["operation"].to_s
        if OPERATIONS.exclude?(operation)
          raise_node_error!("Operation must be one of #{OPERATIONS.join(", ")}", item_index:)
        end

        amount = positive_integer(config["amount"])
        if amount.nil?
          raise_node_error!(
            "Amount must be a positive whole number, got #{config["amount"].inspect}",
            item_index:,
          )
        end

        policy = config["insufficient_balance_policy"].to_s.presence || "clamp_to_zero"
        if INSUFFICIENT_BALANCE_POLICIES.exclude?(policy)
          raise_node_error!(
            "Insufficient balance policy must be one of #{INSUFFICIENT_BALANCE_POLICIES.join(", ")}",
            item_index:,
          )
        end

        idempotency_key = config["idempotency_key"].to_s.strip
        if idempotency_key.blank?
          raise_node_error!("Idempotency key is required", item_index:)
        end
        if idempotency_key.length > MAX_IDEMPOTENCY_KEY_LENGTH
          raise_node_error!(
            "Idempotency key must be at most #{MAX_IDEMPOTENCY_KEY_LENGTH} characters",
            item_index:,
          )
        end

        reference_id = nil
        raw_reference_id = config["reference_id"].to_s.strip
        if raw_reference_id.present?
          reference_id = Integer(raw_reference_id, exception: false)
          if reference_id.nil?
            raise_node_error!(
              "Reference id must be a whole number, got #{config["reference_id"].inspect}",
              item_index:,
            )
          end
        end

        existing_entry = ::DiscourseCosmeticsStore::LedgerEntry.find_by(
          idempotency_key: idempotency_key,
        )
        if existing_entry && existing_entry.user_id != user.id
          raise_node_error!(
            "Idempotency key is already used by another user's ledger entry",
            item_index:,
          )
        end

        wallet_before = ::DiscourseCosmeticsStore::WalletService.fetch(user)
        balance_before = wallet_before.balance.to_i
        debt_before = wallet_before.debt.to_i

        begin
          if operation == "credit"
            ::DiscourseCosmeticsStore::WalletService.credit!(
              user: user,
              amount: amount,
              entry_type: "workflow_credit",
              idempotency_key: idempotency_key,
              reason: config["reason"].to_s.presence,
              reference_type: config["reference_type"].to_s.presence || "workflow_adjustment",
              reference_id: reference_id,
            )
          else
            ::DiscourseCosmeticsStore::WalletService.penalize!(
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
               ::DiscourseCosmeticsStore::WalletService::InsufficientBalance => e
          raise_node_error!(e.message, item_index:)
        end

        entry =
          ::DiscourseCosmeticsStore::LedgerEntry.find_by(idempotency_key: idempotency_key)
        if entry.nil?
          raise_node_error!("Orbs ledger entry #{idempotency_key} was not written", item_index:)
        end

        wallet_after = ::DiscourseCosmeticsStore::Wallet.find_by(user_id: user.id)
        balance_after = wallet_after.balance.to_i
        debt_after = wallet_after.debt.to_i
        net_change = (balance_after - balance_before) + (debt_before - debt_after)
        actual_amount = operation == "debit" ? -net_change : net_change

        status =
          if existing_entry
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
          raise_node_error!("User id must be a whole number, got #{value.inspect}", item_index:)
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
