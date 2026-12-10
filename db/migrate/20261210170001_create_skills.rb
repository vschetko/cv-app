class CreateSkills < ActiveRecord::Migration[8.1]
  def change
    create_table :skills do |t|
      t.references :skill_group, null: false, foreign_key: true
      t.string :name_en, null: false
      t.string :name_pl
      t.integer :position, null: false
      t.timestamps
    end
  end
end
