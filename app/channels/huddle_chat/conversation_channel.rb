module HuddleChat
  # Cable transport (opt-in). Streams assistant deltas for one conversation.
  # Authorization defers to the host's ActionCable connection, which is
  # expected to `identified_by :current_user` (Blazer-style host integration).
  #
  # The superclass is resolved at load time so hosts WITHOUT ActionCable
  # (e.g. --api or --skip-action-cable apps) still eager-load in production.
  # The channel is only ever instantiated when the cable transport is used,
  # which by definition requires ActionCable to be present.
  cable_base = defined?(ActionCable::Channel::Base) ? ActionCable::Channel::Base : Object

  class ConversationChannel < cable_base
    def subscribed
      conversation = Conversation.find_by(id: params[:id])

      if conversation && readable?(conversation)
        stream_for conversation
      else
        reject
      end
    end

    private

    def readable?(conversation)
      user = connection.try(:current_user)
      resource = connection.try(:current_huddle_resource)
      conversation.readable_by?(user: user, resource: resource)
    end
  end
end
