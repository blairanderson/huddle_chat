module HuddleChat
  # Cable transport only: runs AssistantReply and broadcasts deltas over
  # ConversationChannel. Enqueued by MessagesController when ?transport=cable.
  class GetNextAiMessageJob < ApplicationJob
    queue_as :default

    def perform(conversation_id, model:, user_id: nil, web_search: nil)
      conversation = Conversation.find(conversation_id)
      user = user_id && HuddleChat.user_class&.find_by(id: user_id)

      AssistantReply.new(conversation: conversation, model: model, user: user,
                         web_search: web_search).call do |delta|
        ConversationChannel.broadcast_to(conversation, delta: delta)
      end

      ConversationChannel.broadcast_to(conversation, done: true)
    end
  end
end
