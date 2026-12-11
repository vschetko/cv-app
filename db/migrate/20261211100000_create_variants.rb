class CreateVariants < ActiveRecord::Migration[8.1]
  def change
    create_table :variants do |t|
      t.string :company, null: false
      t.string :token, null: false
      t.string :default_locale, null: false, default: "en"
      t.text :summary_en
      t.text :summary_pl
      t.text :why_en
      t.text :why_pl
      t.string :email
      t.string :phone
      t.timestamps

      t.index "lower(company)", unique: true, name: "index_variants_on_lower_company"
      t.index :token, unique: true
      t.check_constraint "default_locale IN ('en', 'pl')", name: "variants_default_locale_in_list"
    end
  end
end
