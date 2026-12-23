# frozen_string_literal: true

module Jobs
  module DiscourseCosmeticsStore
    class ReconcileWallets < ::Jobs::Scheduled
      every 1.day

      def execute(_args)
        mismatches = ::DiscourseCosmeticsStore::WalletService.reconcile!
        return if mismatches.empty?

        Rails.logger.warn(
          "[#{::DiscourseCosmeticsStore::PLUGIN_NAME}] wallet reconciliation mismatches: " \
            "#{mismatches.first(20).to_json}",
        )
      end
    end
  end
end
