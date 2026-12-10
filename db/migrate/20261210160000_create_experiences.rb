class CreateExperiences < ActiveRecord::Migration[8.1]
  def change
    create_table :experiences do |t|
      t.string :company, null: false
      t.string :location_en, null: false
      t.string :location_pl
      t.timestamps
    end
  end
end
