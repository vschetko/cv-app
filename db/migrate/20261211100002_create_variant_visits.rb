class CreateVariantVisits < ActiveRecord::Migration[8.1]
  def change
    create_table :variant_visits do |t|
      t.references :variant, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :locale, null: false
      t.boolean :pdf, null: false, default: false
      t.datetime :created_at, null: false

      t.index %i[variant_id created_at]
    end
  end
end
