# frozen_string_literal: true

class RecalculateWalletLifetime < ActiveRecord::Migration[7.1]
  def up
    execute <<~SQL
      UPDATE discourse_cosmetics_store_wallets AS wallets
      SET lifetime_earned = COALESCE(stats.earned, 0),
          lifetime_spent = COALESCE(stats.spent, 0),
          updated_at = CURRENT_TIMESTAMP
      FROM (
        SELECT wallet_id,
               SUM(GREATEST(amount - debt_delta, 0)) AS earned,
               SUM(GREATEST(debt_delta - amount, 0)) AS spent
        FROM discourse_cosmetics_store_ledger_entries
        GROUP BY wallet_id
      ) AS stats
      WHERE stats.wallet_id = wallets.id
    SQL

    execute <<~SQL
      UPDATE discourse_cosmetics_store_wallets
      SET lifetime_earned = 0,
          lifetime_spent = 0,
          updated_at = CURRENT_TIMESTAMP
      WHERE id NOT IN (
        SELECT DISTINCT wallet_id FROM discourse_cosmetics_store_ledger_entries
      )
    SQL
  end

  def down
  end
end
