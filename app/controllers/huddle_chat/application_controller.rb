module HuddleChat
  # Base controller for the engine. Inherits from the host's controller
  # (default ApplicationController) so host auth + current_user are in scope,
  # then exposes nil-safe accessors for the current user and workspace scope.
  class ApplicationController < HuddleChat.parent_controller.constantize
    before_action :run_huddle_before_action

    helper_method :current_huddle_user, :current_huddle_resource

    # Resolves the host's current user via the configured `user_method`
    # (default :current_user). Returns nil when unauthenticated or when the
    # host does not respond to the method.
    def current_huddle_user
      return @current_huddle_user if defined?(@current_huddle_user)
      m = HuddleChat.user_method
      @current_huddle_user = (send(m) if m && respond_to?(m, true))
    end

    # Resolves the host's workspace/team scope via `resource_method`.
    # Returns nil in personal-only mode (resource_method unset).
    def current_huddle_resource
      return nil unless HuddleChat.resource_method
      send(HuddleChat.resource_method)
    end

    # Display name for the team library + usage views.
    def user_display_name(user)
      user&.public_send(HuddleChat.user_name)
    end

    private

    def run_huddle_before_action
      m = HuddleChat.before_action_method
      send(m) if m
    end
  end
end
