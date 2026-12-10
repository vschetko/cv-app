class CreateBaseCvImportedSections < ActiveRecord::Migration[8.1]
  def change
    create_table :base_cv_imported_sections do |t|
      t.string :section, null: false, index: { unique: true }
      t.timestamps
    end
  end
end
