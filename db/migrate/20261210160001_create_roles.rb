class CreateRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.references :experience, null: false, foreign_key: true
      t.string :title, null: false
      t.date :start_on, null: false
      t.date :end_on
      t.timestamps

      t.check_constraint "end_on IS NULL OR end_on >= start_on", name: "roles_end_after_start"
    end
  end
end
