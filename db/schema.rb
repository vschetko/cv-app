# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_11_120000) do
  create_table "base_cv_imported_sections", force: :cascade do |t|
    t.string "section", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["section"], name: "index_base_cv_imported_sections_on_section", unique: true
  end

  create_table "bullets", force: :cascade do |t|
    t.integer "experience_id", null: false
    t.text "text_en", null: false
    t.text "text_pl"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["experience_id"], name: "index_bullets_on_experience_id"
  end

  create_table "educations", force: :cascade do |t|
    t.string "degree_en", null: false
    t.string "degree_pl"
    t.string "school_en", null: false
    t.string "school_pl"
    t.integer "start_year", null: false
    t.integer "end_year", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "end_year >= start_year", name: "educations_years_in_order"
  end

  create_table "experiences", force: :cascade do |t|
    t.string "company", null: false
    t.string "location_en", null: false
    t.string "location_pl"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "languages", force: :cascade do |t|
    t.string "name_en", null: false
    t.string "name_pl"
    t.string "level", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.check_constraint "level IN ('a1', 'a2', 'b1', 'b2', 'c1', 'c2', 'native')", name: "languages_level_in_list"
  end

  create_table "links", force: :cascade do |t|
    t.integer "profile_id", null: false
    t.string "label", null: false
    t.string "url", null: false
    t.string "display", null: false
    t.string "icon"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["profile_id"], name: "index_links_on_profile_id"
  end

  create_table "profiles", force: :cascade do |t|
    t.integer "singleton", default: 1, null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "email", null: false
    t.string "availability", null: false
    t.string "headline_en", null: false
    t.string "headline_pl"
    t.string "location_en", null: false
    t.string "location_pl"
    t.string "work_setup_en", null: false
    t.string "work_setup_pl"
    t.text "summary_en", null: false
    t.text "summary_pl"
    t.text "meta_description_en", null: false
    t.text "meta_description_pl"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["singleton"], name: "index_profiles_on_singleton", unique: true
    t.check_constraint "singleton = 1", name: "profiles_singleton"
  end

  create_table "projects", force: :cascade do |t|
    t.string "name_en", null: false
    t.string "name_pl"
    t.string "context_en"
    t.string "context_pl"
    t.text "description_en", null: false
    t.text "description_pl"
    t.string "url"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "revisions", force: :cascade do |t|
    t.json "snapshot", null: false
    t.text "summary"
    t.integer "restored_from_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["restored_from_id"], name: "index_revisions_on_restored_from_id"
  end

  create_table "roles", force: :cascade do |t|
    t.integer "experience_id", null: false
    t.string "title", null: false
    t.date "start_on", null: false
    t.date "end_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["experience_id"], name: "index_roles_on_experience_id"
    t.check_constraint "end_on IS NULL OR end_on >= start_on", name: "roles_end_after_start"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "skill_groups", force: :cascade do |t|
    t.string "name_en", null: false
    t.string "name_pl"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "skills", force: :cascade do |t|
    t.integer "skill_group_id", null: false
    t.string "name_en", null: false
    t.string "name_pl"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["skill_group_id"], name: "index_skills_on_skill_group_id"
  end

  create_table "stack_items", force: :cascade do |t|
    t.integer "project_id", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_stack_items_on_project_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "variant_choices", force: :cascade do |t|
    t.integer "variant_id", null: false
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.string "choice", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["variant_id", "item_type", "item_id"], name: "index_variant_choices_on_variant_id_and_item_type_and_item_id", unique: true
    t.check_constraint "choice IN ('highlight', 'hide')", name: "variant_choices_choice_in_list"
    t.check_constraint "item_type IN ('Experience', 'Skill', 'Project')", name: "variant_choices_item_type_in_list"
  end

  create_table "variant_visits", force: :cascade do |t|
    t.integer "variant_id", null: false
    t.string "locale", null: false
    t.boolean "pdf", default: false, null: false
    t.datetime "created_at", null: false
    t.index ["variant_id", "created_at"], name: "index_variant_visits_on_variant_id_and_created_at"
  end

  create_table "variants", force: :cascade do |t|
    t.string "company", null: false
    t.string "token", null: false
    t.string "default_locale", default: "en", null: false
    t.text "summary_en"
    t.text "summary_pl"
    t.text "why_en"
    t.text "why_pl"
    t.string "email"
    t.string "phone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "job_title"
    t.index "lower(company)", name: "index_variants_on_lower_company", unique: true
    t.index ["token"], name: "index_variants_on_token", unique: true
    t.check_constraint "default_locale IN ('en', 'pl')", name: "variants_default_locale_in_list"
  end

  add_foreign_key "bullets", "experiences"
  add_foreign_key "links", "profiles"
  add_foreign_key "revisions", "revisions", column: "restored_from_id"
  add_foreign_key "roles", "experiences"
  add_foreign_key "sessions", "users"
  add_foreign_key "skills", "skill_groups"
  add_foreign_key "stack_items", "projects"
  add_foreign_key "variant_choices", "variants", on_delete: :cascade
  add_foreign_key "variant_visits", "variants", on_delete: :cascade
end
