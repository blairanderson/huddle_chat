module HuddleChat
  # Two-part ownership shared by Conversation and Message:
  #   * `user`     — the creator, a nil-safe association to the host's user
  #                  class (Blazer pattern; resolved at load time).
  #   * `resource` — a polymorphic workspace/team scope defined by the host.
  module Ownable
    extend ActiveSupport::Concern

    included do
      # class_name is nil when no user model resolves; Rails then falls back to
      # inferring "User", which is only ever dereferenced through the guarded
      # #owner_name / association access below — never at load time.
      belongs_to :user, class_name: HuddleChat.user_class&.name, optional: true
      belongs_to :resource, polymorphic: true, optional: true

      scope :owned_by,    ->(user_id)   { where(user_id: user_id) }
      scope :in_resource, ->(type, id)  { where(resource_type: type, resource_id: id) }
    end

    # Display name for the creator. Returns nil (never raises) when the host
    # ships no user model, so the team library / usage views degrade cleanly.
    def owner_name
      return nil unless HuddleChat.user_class
      user&.public_send(HuddleChat.user_name)
    rescue NameError
      nil
    end
  end
end
