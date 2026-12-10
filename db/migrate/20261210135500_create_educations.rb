class CreateEducations < ActiveRecord::Migration[8.1]
  def change
    create_table :educations do |t|
      t.string :degree_en, null: false
      t.string :degree_pl
      t.string :school_en, null: false
      t.string :school_pl
      t.integer :start_year, null: false
      t.integer :end_year, null: false
      t.timestamps

      t.check_constraint "end_year >= start_year", name: "educations_years_in_order"
    end
  end
end
