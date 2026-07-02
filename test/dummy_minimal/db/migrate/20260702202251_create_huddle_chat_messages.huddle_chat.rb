# This migration comes from huddle_chat (originally 20260101000011)
class CreateHuddleChatMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :huddle_chat_messages do |t|
      t.references :conversation, null: false,
        foreign_key: { to_table: :huddle_chat_conversations }
      t.bigint   :user_id
      t.string   :resource_type
      t.bigint   :resource_id
      t.string   :role, null: false
      t.text     :content
      t.string   :model_slug
      t.integer  :prompt_tokens
      t.integer  :completion_tokens
      t.integer  :cost_micros
      t.datetime :completed_at
      t.datetime :cancelled_at
      t.string   :cancelled_by
      t.text     :error

      t.timestamps
    end

    add_index :huddle_chat_messages, :user_id
    add_index :huddle_chat_messages, %i[resource_type resource_id]
  end
end
