class CreateVariantChoices < ActiveRecord::Migration[8.1]
  def change
    create_table :variant_choices do |t|
      t.references :variant, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :item_type, null: false
      t.integer :item_id, null: false
      t.string :choice, null: false
      t.timestamps

      t.index %i[variant_id item_type item_id], unique: true
      t.check_constraint "item_type IN ('Experience', 'Skill', 'Project')", name: "variant_choices_item_type_in_list"
      t.check_constraint "choice IN ('highlight', 'hide')", name: "variant_choices_choice_in_list"
    end
  end
end
