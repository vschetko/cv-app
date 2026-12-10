class CreateRevisions < ActiveRecord::Migration[8.1]
  def change
    create_table :revisions do |t|
      t.json :snapshot, null: false
      t.text :summary
      t.references :restored_from, foreign_key: { to_table: :revisions }
      t.timestamps
    end
  end
end
