class CreateSkillGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :skill_groups do |t|
      t.string :name_en, null: false
      t.string :name_pl
      t.integer :position, null: false
      t.timestamps
    end
  end
end
