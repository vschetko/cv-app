class CreateProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :profiles do |t|
      t.integer :singleton, null: false, default: 1
      t.string :first_name, null: false
      t.string :last_name, null: false
      t.string :email, null: false
      t.string :availability, null: false
      t.string :headline_en, null: false
      t.string :headline_pl
      t.string :location_en, null: false
      t.string :location_pl
      t.string :work_setup_en, null: false
      t.string :work_setup_pl
      t.text :summary_en, null: false
      t.text :summary_pl
      t.text :meta_description_en, null: false
      t.text :meta_description_pl
      t.timestamps

      t.index :singleton, unique: true
      t.check_constraint "singleton = 1", name: "profiles_singleton"
    end
  end
end
