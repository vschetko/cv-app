class CreateBullets < ActiveRecord::Migration[8.1]
  def change
    create_table :bullets do |t|
      t.references :experience, null: false, foreign_key: true
      t.text :text_en, null: false
      t.text :text_pl
      t.integer :position, null: false
      t.timestamps
    end
  end
end
