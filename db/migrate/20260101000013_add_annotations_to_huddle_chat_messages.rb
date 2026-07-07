class AddAnnotationsToHuddleChatMessages < ActiveRecord::Migration[6.1]
  def change
    # JSON-serialized array of OpenRouter annotations (e.g. url_citation
    # entries produced by the web search server tool).
    add_column :huddle_chat_messages, :annotations, :text
  end
end
