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

ActiveRecord::Schema[8.1].define(version: 2026_01_01_000013) do
  create_table "huddle_chat_conversations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_message_at"
    t.datetime "published_at"
    t.string "published_by"
    t.bigint "resource_id"
    t.string "resource_type"
    t.string "title"
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["published_at"], name: "index_huddle_chat_conversations_on_published_at"
    t.index ["resource_type", "resource_id"], name: "idx_on_resource_type_resource_id_8e2f262360"
    t.index ["user_id"], name: "index_huddle_chat_conversations_on_user_id"
  end

  create_table "huddle_chat_messages", force: :cascade do |t|
    t.text "annotations"
    t.datetime "cancelled_at"
    t.string "cancelled_by"
    t.datetime "completed_at"
    t.integer "completion_tokens"
    t.text "content"
    t.integer "conversation_id", null: false
    t.integer "cost_micros"
    t.datetime "created_at", null: false
    t.text "error"
    t.string "model_slug"
    t.integer "prompt_tokens"
    t.bigint "resource_id"
    t.string "resource_type"
    t.string "role", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["conversation_id"], name: "index_huddle_chat_messages_on_conversation_id"
    t.index ["resource_type", "resource_id"], name: "index_huddle_chat_messages_on_resource_type_and_resource_id"
    t.index ["user_id"], name: "index_huddle_chat_messages_on_user_id"
  end

  create_table "huddle_chat_models", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "completion_price_micros"
    t.integer "context_length"
    t.datetime "created_at", null: false
    t.string "name"
    t.integer "prompt_price_micros"
    t.string "slug", null: false
    t.datetime "synced_at"
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_huddle_chat_models_on_slug", unique: true
  end

  create_table "teams", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name"
    t.datetime "updated_at", null: false
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.string "email"
    t.string "name"
    t.datetime "updated_at", null: false
  end

  add_foreign_key "huddle_chat_messages", "huddle_chat_conversations", column: "conversation_id"
end
