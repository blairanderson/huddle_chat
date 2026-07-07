module HuddleChat
  # Serves the React SPA shell with a bootstrap JSON payload. All data access
  # happens through the JSON API; this only renders the container + config.
  class AppController < ApplicationController
    def show
      render "huddle_chat/app/show", layout: false
    end

    helper_method :huddle_bootstrap

    def huddle_bootstrap
      user = current_huddle_user
      {
        mount_path: huddle_chat.root_path,
        api_base:   huddle_chat.root_path.chomp("/") + "/api/v1",
        csrf_token: form_authenticity_token,
        default_model: HuddleChat.default_model,
        default_prompts: Array(HuddleChat.default_prompts).map(&:to_s),
        web_search: !!HuddleChat.web_search,
        streaming: streaming_config,
        user: user && {
          identifier: user.id,
          name:       user_display_name(user),
          email:      user.try(:email)
        },
        is_admin: !!(user && HuddleChat.authorize_admin.call(user))
      }
    end

    private

    def streaming_config
      transports =
        case HuddleChat.streaming
        when :off   then [ "json" ]
        when :sse   then [ "sse", "json" ]
        when :cable then [ "cable", "json" ]
        else             [ "sse", "json" ]
        end
      { transports: transports, default: transports.first }
    end
  end
end
