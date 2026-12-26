# frozen_string_literal: true

class LocalizeDefaultMissionsV2 < ActiveRecord::Migration[7.1]
  PAIRS = {
    "ilk-gonderi" => "first-post",
    "on-gonderi" => "ten-posts",
    "uc-konu" => "three-topics",
    "yedi-gun" => "seven-days",
    "on-begeni" => "ten-likes",
  }.freeze

  LOCALIZED_TEXT = {
    "first-post" => {
      "zh_CN" => { name: "初次发帖", description: "在社区发布第一条帖子。" },
      "en" => { name: "First Step", description: "Share your first post in the community." },
    },
    "ten-posts" => {
      "zh_CN" => { name: "参与讨论", description: "累计发布 10 条帖子。" },
      "en" => { name: "Join the Conversation", description: "Reach a total of 10 posts." },
    },
    "three-topics" => {
      "zh_CN" => { name: "话题创作者", description: "创建 3 个话题。" },
      "en" => { name: "Topic Creator", description: "Create 3 topics." },
    },
    "seven-days" => {
      "zh_CN" => { name: "常客", description: "在 7 个不同日期访问社区。" },
      "en" => { name: "Regular Visitor", description: "Visit the community on 7 different days." },
    },
    "ten-likes" => {
      "zh_CN" => { name: "社区宠儿", description: "你的帖子累计获得 10 个赞。" },
      "en" => { name: "Community Favorite", description: "Receive 10 likes on your posts." },
    },
  }.freeze

  KNOWN_NAMES = %w[
    First\ Step
    Join\ the\ Conversation
    Topic\ Creator
    Regular\ Visitor
    Community\ Favorite
    初次发帖
    参与讨论
    话题创作者
    常客
    社区宠儿
  ].freeze

  def up
    return unless table_exists?(:discourse_cosmetics_store_missions)

    PAIRS.each do |old_key, new_key|
      old_row = mission_row(old_key)
      new_row = mission_row(new_key)
      next if old_row.nil? && new_row.nil?

      target = old_row || new_row
      other = old_row && new_row ? new_row : nil
      merge_claims!(target["id"], other["id"]) if other
      update_text = !old_row.nil? || new_row.nil? || known_default_name?(target["name"])
      update_mission!(target["id"], new_key, update_text)
    end
  end

  def down
    return unless table_exists?(:discourse_cosmetics_store_missions)

    PAIRS.each do |old_key, new_key|
      next if mission_row(old_key)

      execute <<~SQL
        UPDATE discourse_cosmetics_store_missions
        SET key = #{quote(old_key)}, updated_at = CURRENT_TIMESTAMP
        WHERE key = #{quote(new_key)}
      SQL
    end
  end

  private

  def mission_row(key)
    select_one(
      "SELECT id, key, name, description FROM discourse_cosmetics_store_missions " \
        "WHERE key = #{quote(key)} LIMIT 1",
    )
  end

  def known_default_name?(name)
    KNOWN_NAMES.include?(name.to_s)
  end

  def merge_claims!(target_id, other_id)
    execute <<~SQL
      INSERT INTO discourse_cosmetics_store_mission_claims
        (mission_id, user_id, progress_at_claim, reward, idempotency_key, created_at, updated_at)
      SELECT #{quote(target_id)}, user_id, progress_at_claim, reward, idempotency_key, created_at, updated_at
      FROM discourse_cosmetics_store_mission_claims
      WHERE mission_id = #{quote(other_id)}
      ON CONFLICT (mission_id, user_id) DO NOTHING
    SQL
    execute <<~SQL
      DELETE FROM discourse_cosmetics_store_mission_claims
      WHERE mission_id = #{quote(other_id)}
    SQL
    execute <<~SQL
      DELETE FROM discourse_cosmetics_store_missions
      WHERE id = #{quote(other_id)}
    SQL
  end

  def update_mission!(id, key, update_text)
    return unless update_text

    text = localized_text(key)
    execute <<~SQL
      UPDATE discourse_cosmetics_store_missions
      SET key = #{quote(key)},
          name = #{quote(text[:name])},
          description = #{quote(text[:description])},
          updated_at = CURRENT_TIMESTAMP
      WHERE id = #{quote(id)}
    SQL
  end

  def localized_text(key)
    locale = defined?(SiteSetting) && SiteSetting.default_locale.to_s.start_with?("zh") ? "zh_CN" : "en"
    LOCALIZED_TEXT.dig(key, locale) || LOCALIZED_TEXT.dig(key, "en")
  end

  def quote(value)
    connection.quote(value)
  end
end
