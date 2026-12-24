# frozen_string_literal: true

module ::DiscourseCosmeticsStore
  class PenaltyNotification
    def self.deliver(user:, amount:, reason:, balance_after:, idempotency_key:)
      return unless user&.persisted?
      return unless Notification.types[DiscourseCosmeticsStore::PENALTY_NOTIFICATION_NAME] ==
                    DiscourseCosmeticsStore::PENALTY_NOTIFICATION_TYPE

      data =
        {
          amount: amount.to_i,
          reason: reason.to_s,
          balance_after: balance_after.to_i,
          idempotency_key: idempotency_key.to_s,
        }.to_json

      notification =
        Notification.find_or_initialize_by(
          user_id: user.id,
          notification_type: DiscourseCosmeticsStore::PENALTY_NOTIFICATION_TYPE,
          data: data,
        )

      return notification if notification.persisted?

      # A penalty already shows up in the wallet and the activity feed. The
      # notification is an in-app hint, so it must never fan out an email.
      notification.skip_send_email = true
      notification.save!
      notification
    rescue StandardError => error
      # The Orbs have already moved before this method runs. Notification
      # delivery is best-effort so a UI-side failure can never make the caller
      # report a failed penalty for a transaction that really happened.
      Rails.logger.warn(
        "[#{DiscourseCosmeticsStore::PLUGIN_NAME}] penalty notification failed " \
          "user_id=#{user&.id} key=#{idempotency_key}: #{error.class}: #{error.message}",
      )
      nil
    end
  end
end
