class CreateLanguages < ActiveRecord::Migration[8.1]
  def change
    create_table :languages do |t|
      t.string :name_en, null: false
      t.string :name_pl
      t.string :level, null: false
      t.integer :position, null: false
      t.timestamps

      t.check_constraint "level IN ('a1', 'a2', 'b1', 'b2', 'c1', 'c2', 'native')", name: "languages_level_in_list"
    end
  end
end
