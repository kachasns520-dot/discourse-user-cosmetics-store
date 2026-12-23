# frozen_string_literal: true

# Read-only preflight for installing or upgrading discourse-user-cosmetics-store.
# Usage: bundle exec rails runner script/preflight_store.rb

def table_exists?(name)
  ActiveRecord::Base.connection.data_source_exists?(name)
rescue StandardError
  false
end

def scalar(sql)
  ActiveRecord::Base.connection.select_value(sql).to_i
rescue StandardError => error
  puts "ERR #{error.class}: #{error.message}"
  -1
end

failures = []

puts "Discourse=#{Discourse::VERSION::STRING} Rails=#{Rails.version} Ruby=#{RUBY_VERSION}"

a_tables = %w[
  discourse_user_cosmetics_items
  discourse_user_cosmetics_item_groups
  discourse_user_cosmetics_user_items
  discourse_user_cosmetics_user_selections
  discourse_user_cosmetics_loadouts
  discourse_user_cosmetics_effect_layers
]

missing_a = a_tables.reject { |table| table_exists?(table) }
puts "A_TABLES_MISSING=#{missing_a.join(',')}"
failures << "missing A tables: #{missing_a.join(',')}" if missing_a.any?

b_tables = %w[
  discourse_cosmetics_store_products
  discourse_cosmetics_store_product_items
  discourse_cosmetics_store_wallets
  discourse_cosmetics_store_ledger_entries
  discourse_cosmetics_store_purchases
  discourse_cosmetics_store_gifts
  discourse_cosmetics_store_payments
  discourse_cosmetics_store_payment_events
  discourse_cosmetics_store_payment_refunds
  discourse_cosmetics_store_missions
  discourse_cosmetics_store_mission_claims
  discourse_cosmetics_store_orb_packages
]
existing_b = b_tables.select { |table| table_exists?(table) }
puts "B_TABLES_EXISTING=#{existing_b.length}/#{b_tables.length}"

if missing_a.empty?
  checks = {
    "A_USER_ITEMS_MISSING_ITEM" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_user_items ui LEFT JOIN discourse_user_cosmetics_items i ON i.id = ui.item_id WHERE i.id IS NULL",
    "A_USER_ITEMS_MISSING_USER" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_user_items ui LEFT JOIN users u ON u.id = ui.user_id WHERE u.id IS NULL",
    "A_SELECTIONS_MISSING_USER" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_user_selections s LEFT JOIN users u ON u.id = s.user_id WHERE u.id IS NULL",
    "A_SELECTIONS_MISSING_ITEM" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_user_selections s WHERE (s.avatar_frame_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM discourse_user_cosmetics_items i WHERE i.id = s.avatar_frame_item_id)) OR (s.nameplate_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM discourse_user_cosmetics_items i WHERE i.id = s.nameplate_item_id)) OR (s.card_decoration_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM discourse_user_cosmetics_items i WHERE i.id = s.card_decoration_item_id)) OR (s.profile_effect_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM discourse_user_cosmetics_items i WHERE i.id = s.profile_effect_item_id))",
    "A_ITEM_GROUPS_MISSING_GROUP" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_item_groups g LEFT JOIN groups gr ON gr.id = g.group_id WHERE gr.id IS NULL",
    "A_ITEM_GROUPS_MISSING_ITEM" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_item_groups g LEFT JOIN discourse_user_cosmetics_items i ON i.id = g.item_id WHERE i.id IS NULL",
    "A_LOADOUTS_MISSING_USER" =>
      "SELECT COUNT(*) FROM discourse_user_cosmetics_loadouts l LEFT JOIN users u ON u.id = l.user_id WHERE u.id IS NULL",
  }

  checks.each do |name, sql|
    value = scalar(sql)
    puts "#{name}=#{value}"
    failures << "#{name}=#{value}" if value.positive?
  end
end

if table_exists?("discourse_cosmetics_store_wallets") && table_exists?("discourse_cosmetics_store_ledger_entries")
  mismatch = scalar(<<~SQL)
    SELECT COUNT(*) FROM (
      SELECT w.id
      FROM discourse_cosmetics_store_wallets w
      LEFT JOIN discourse_cosmetics_store_ledger_entries l ON l.wallet_id = w.id
      GROUP BY w.id
      HAVING w.balance <> COALESCE(SUM(l.amount), 0) OR w.debt <> COALESCE(SUM(l.debt_delta), 0)
    ) mismatches
  SQL
  puts "WALLET_BALANCE_OR_DEBT_MISMATCH=#{mismatch}"
  failures << "wallet balance/debt mismatch=#{mismatch}" if mismatch.positive?

  lifetime = scalar(<<~SQL)
    SELECT COUNT(*) FROM (
      SELECT w.id
      FROM discourse_cosmetics_store_wallets w
      LEFT JOIN discourse_cosmetics_store_ledger_entries l ON l.wallet_id = w.id
      GROUP BY w.id
      HAVING w.lifetime_earned <> COALESCE(SUM(GREATEST(l.amount - l.debt_delta, 0)), 0)
          OR w.lifetime_spent <> COALESCE(SUM(GREATEST(l.debt_delta - l.amount, 0)), 0)
    ) mismatches
  SQL
  puts "WALLET_LIFETIME_MISMATCH=#{lifetime}"
  puts "WARN wallet lifetime mismatch=#{lifetime}" if lifetime.positive?

  null_ref = scalar("SELECT COUNT(*) FROM discourse_cosmetics_store_ledger_entries WHERE reference_type IS NULL")
  puts "LEDGER_NULL_REFERENCE=#{null_ref}"
  puts "WARN unattributed ledger entries=#{null_ref}" if null_ref.positive?
end

puts failures.empty? ? "RESULT=OK" : "RESULT=BLOCKED"
exit(failures.empty? ? 0 : 1)
