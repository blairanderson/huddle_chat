class CreateHuddleChatConversations < ActiveRecord::Migration[6.1]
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
    add_index :huddle_chat_conversations, %i[resource_type resource_id],
      name: "idx_hc_conversations_on_resource"
    add_index :huddle_chat_conversations, :published_at
  end
end
