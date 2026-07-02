# This migration comes from huddle_chat (originally 20260101000012)
class CreateHuddleChatModels < ActiveRecord::Migration[8.0]
  def change
    create_table :huddle_chat_models do |t|
      t.string   :slug, null: false
      t.string   :name
      t.integer  :context_length
      t.integer  :prompt_price_micros
      t.integer  :completion_price_micros
      t.boolean  :active, null: false, default: true
      t.datetime :synced_at

      t.timestamps
    end

    add_index :huddle_chat_models, :slug, unique: true
  end
end
