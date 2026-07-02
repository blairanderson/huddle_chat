module HuddleChat
  module Api
    module V1
      # Bootstrap endpoint: returns the current user + workspace context the
      # React SPA needs on load. Gated by BaseController's 401.
      class SessionsController < BaseController
        def show
          user = current_huddle_user
          resource = current_huddle_resource

          render json: {
            user: {
              identifier: user.id,
              name: user_display_name(user),
              email: user.try(:email)
            },
            resource: resource && {
              type: resource.class.polymorphic_name,
              id: resource.id
            },
            is_admin: !!HuddleChat.authorize_admin.call(user)
          }
        end
      end
    end
  end
end
