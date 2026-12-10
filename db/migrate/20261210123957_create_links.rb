class CreateLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :links do |t|
      t.references :profile, null: false, foreign_key: true
      t.string :label, null: false
      t.string :url, null: false
      t.string :display, null: false
      t.string :icon
      t.integer :position, null: false
      t.timestamps
    end
  end
end
