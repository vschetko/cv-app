class CreateProjects < ActiveRecord::Migration[8.1]
  def change
    create_table :projects do |t|
      t.string :name_en, null: false
      t.string :name_pl
      t.string :context_en
      t.string :context_pl
      t.text :description_en, null: false
      t.text :description_pl
      t.string :url
      t.integer :position, null: false
      t.timestamps
    end
  end
end
