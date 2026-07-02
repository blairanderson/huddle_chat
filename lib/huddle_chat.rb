require "huddle_chat/version"
require "huddle_chat/engine"
require "huddle_chat/configuration"

module HuddleChat
  # Raised by a transport sink to abort an in-flight stream (Stop button /
  # client disconnect). AssistantReply catches it and persists the partial.
  class StreamCancelled < StandardError; end
end
