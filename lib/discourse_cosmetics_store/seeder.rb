# frozen_string_literal: true

module ::DiscourseCosmeticsStore
  class Seeder
    DEFAULT_MISSIONS = [
      {
        key: "first-post",
        metric: "posts_created",
        target: 1,
        reward: 25,
        icon: "✦",
        sort_order: 10,
      },
      {
        key: "ten-posts",
        metric: "posts_created",
        target: 10,
        reward: 75,
        icon: "💬",
        sort_order: 20,
      },
      {
        key: "three-topics",
        metric: "topics_created",
        target: 3,
        reward: 100,
        icon: "▤",
        sort_order: 30,
      },
      {
        key: "seven-days",
        metric: "days_visited",
        target: 7,
        reward: 125,
        icon: "◷",
        sort_order: 40,
      },
      {
        key: "ten-likes",
        metric: "likes_received",
        target: 10,
        reward: 150,
        icon: "♥",
        sort_order: 50,
      },
    ].freeze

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

    def self.seed_defaults!
      return unless ActiveRecord::Base.connection.table_exists?(:discourse_cosmetics_store_missions)

      DEFAULT_MISSIONS.each do |attributes|
        text = localized_text(attributes[:key])
        Mission.find_or_create_by!(key: attributes[:key]) do |mission|
          mission.assign_attributes(attributes.except(:key).merge(text))
        end
      end
    rescue StandardError => error
      Rails.logger.warn(
        "[#{DiscourseCosmeticsStore::PLUGIN_NAME}] default mission seed failed: " \
          "#{error.class}: #{error.message}",
      )
    end

    def self.localized_text(key)
      locale = SiteSetting.default_locale.to_s.start_with?("zh") ? "zh_CN" : "en"
      LOCALIZED_TEXT.dig(key, locale) || LOCALIZED_TEXT.dig(key, "en") || {}
    end
  end
end
