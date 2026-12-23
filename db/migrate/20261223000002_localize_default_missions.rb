# frozen_string_literal: true

class LocalizeDefaultMissions < ActiveRecord::Migration[7.1]
  # Default mission keys remain stable for existing installations. Renaming
  # them would create duplicate seeded missions when the seeder runs again.
  def up
  end

  def down
  end
end
