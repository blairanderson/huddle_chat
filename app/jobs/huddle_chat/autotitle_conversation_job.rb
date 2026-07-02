module HuddleChat
  # After the first assistant reply, ask a cheap model to name the thread.
  class AutotitleConversationJob < ApplicationJob
    queue_as :default

    def perform(conversation)
      first = conversation.messages.first
      return if first.nil?

      messages = [
        { role: "system", content: "Generate a concise 3-6 word title for this conversation. Reply with only the title, no quotes." },
        { role: "user",   content: first.content.to_s.truncate(500) }
      ]

      title = OpenRouter::Client.new.chat(messages: messages, model: HuddleChat.default_model)
      cleaned = title.to_s.strip.delete('"').truncate(120)
      conversation.update!(title: cleaned) if cleaned.present?
    end
  end
end
