# This migration comes from huddle_chat (originally 20260101000010)
class CreateHuddleChatConversations < ActiveRecord::Migration[8.0]
  def change
    create_table :huddle_chat_conversations do |t|
      t.string   :title
      t.bigint   :user_id
      t.string   :resource_type
      t.bigint   :resource_id
      t.datetime :published_at
      t.string   :published_by
      t.datetime :last_message_at

      t.timestamps
    end

    add_index :huddle_chat_conversations, :user_id
    add_index :huddle_chat_conversations, %i[resource_type resource_id]
    add_index :huddle_chat_conversations, :published_at
  end
end
