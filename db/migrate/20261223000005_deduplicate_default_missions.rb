# frozen_string_literal: true

class DeduplicateDefaultMissions < ActiveRecord::Migration[7.1]
  PAIRS = {
    "ilk-gonderi" => "first-post",
    "on-gonderi" => "ten-posts",
    "uc-konu" => "three-topics",
    "yedi-gun" => "seven-days",
    "on-begeni" => "ten-likes",
  }.freeze

  def up
    PAIRS.each do |old_key, new_key|
      old_id = connection.select_value(
        "SELECT id FROM discourse_cosmetics_store_missions WHERE key = #{connection.quote(old_key)} LIMIT 1",
      )
      new_id = connection.select_value(
        "SELECT id FROM discourse_cosmetics_store_missions WHERE key = #{connection.quote(new_key)} LIMIT 1",
      )
      next if old_id.blank? || new_id.blank?

      execute <<~SQL
        INSERT INTO discourse_cosmetics_store_mission_claims
          (mission_id, user_id, progress_at_claim, reward, idempotency_key, created_at, updated_at)
        SELECT #{connection.quote(old_id)}, user_id, progress_at_claim, reward, idempotency_key, created_at, updated_at
        FROM discourse_cosmetics_store_mission_claims
        WHERE mission_id = #{connection.quote(new_id)}
        ON CONFLICT (mission_id, user_id) DO NOTHING
      SQL

      execute <<~SQL
        DELETE FROM discourse_cosmetics_store_mission_claims
        WHERE mission_id = #{connection.quote(new_id)}
      SQL

      execute <<~SQL
        DELETE FROM discourse_cosmetics_store_missions
        WHERE id = #{connection.quote(new_id)}
      SQL
    end
  end

  def down
  end
end
