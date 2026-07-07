module HuddleChat
  module Api
    module V1
      # Base for all JSON API controllers. Enforces authentication by
      # returning a 401 when the host has no current user in scope, and
      # centralizes JSON serialization for the API.
      class BaseController < HuddleChat::ApplicationController
        before_action :require_huddle_user

        private

        def require_huddle_user
          head :unauthorized unless current_huddle_user
        end

        # Stamps ownership on a record regardless of the host's user shape:
        # an ActiveRecord user uses the association; a PORO/string identity
        # with an integer id sets user_id directly; absent auth leaves it nil.
        def stamp_owner(record)
          user = current_huddle_user
          if user.is_a?(ActiveRecord::Base) && record.respond_to?(:user=)
            record.user = user
          elsif user.respond_to?(:id) && user.id.is_a?(Integer)
            record.user_id = user.id
          end
          record.resource = current_huddle_resource if record.respond_to?(:resource=)
          record
        end

        def conversation_json(conversation, include_messages: false)
          json = {
            id:              conversation.id,
            title:           conversation.title,
            published:       conversation.published?,
            published_at:    conversation.published_at,
            published_by:    conversation.published_by,
            last_message_at: conversation.last_message_at,
            owner_name:      conversation.owner_name,
            mine:            conversation.user_id == current_huddle_user&.id,
            created_at:      conversation.created_at
          }
          json[:messages] = conversation.messages.map { |m| message_json(m) } if include_messages
          json
        end

        def message_json(message)
          {
            id:                message.id,
            role:              message.role,
            content:           message.content,
            model_slug:        message.model_slug,
            prompt_tokens:     message.prompt_tokens,
            completion_tokens: message.completion_tokens,
            cost_micros:       message.cost_micros,
            annotations:       message.annotations,
            completed_at:      message.completed_at,
            cancelled_at:      message.cancelled_at,
            error:             message.error,
            created_at:        message.created_at
          }
        end

        def model_json(model)
          {
            slug:                    model.slug,
            name:                    model.name,
            context_length:          model.context_length,
            prompt_price_micros:     model.prompt_price_micros,
            completion_price_micros: model.completion_price_micros
          }
        end
      end
    end
  end
end
