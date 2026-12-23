# frozen_string_literal: true

class AddWalletCheckConstraints < ActiveRecord::Migration[7.1]
  def up
    add_check_constraint :discourse_cosmetics_store_wallets,
                         "balance >= 0",
                         name: "dcs_wallets_balance_non_negative",
                         validate: false
    add_check_constraint :discourse_cosmetics_store_wallets,
                         "debt >= 0",
                         name: "dcs_wallets_debt_non_negative",
                         validate: false
    validate_check_constraint :discourse_cosmetics_store_wallets,
                              name: "dcs_wallets_balance_non_negative"
    validate_check_constraint :discourse_cosmetics_store_wallets,
                              name: "dcs_wallets_debt_non_negative"
  end

  def down
    remove_check_constraint :discourse_cosmetics_store_wallets,
                            name: "dcs_wallets_balance_non_negative"
    remove_check_constraint :discourse_cosmetics_store_wallets,
                            name: "dcs_wallets_debt_non_negative"
  end
end
