module HuddleChat
  module Api
    module V1
      # Creates a user message and produces the assistant reply. Negotiates a
      # transport (SSE / cable / JSON) but delegates all OpenRouter + persistence
      # work to AssistantReply, so every transport yields an identical Message.
      class MessagesController < BaseController
        include ActionController::Live

        def create
          conversation = Conversation.owned_by(current_huddle_user.id).find_by(id: params[:conversation_id])
          return head :not_found unless conversation

          user_message = conversation.messages.new(role: "user", content: message_params[:content])
          stamp_owner(user_message)
          user_message.resource_type = conversation.resource_type
          user_message.resource_id   = conversation.resource_id
          user_message.save!

          model = params[:model].presence || HuddleChat.default_model

          case transport
          when :cable then reply_over_cable(conversation, model)
          when :sse   then reply_over_sse(conversation, model)
          else             reply_as_json(conversation, model)
          end
        end

        private

        def transport
          return :json  if HuddleChat.streaming == :off
          return :cable if params[:transport] == "cable"
          return :json  if params[:transport] == "json"
          return :sse   if request.accepts.any? { |type| type.to_s == "text/event-stream" }
          :json
        end

        # Per-message override for the web search server tool: true/false when
        # the client sent one, nil to defer to the configured default.
        def web_search_param
          return nil unless params.key?(:web_search)
          ActiveModel::Type::Boolean.new.cast(params[:web_search])
        end

        # Tier 1 — SSE. Holds the connection; streams deltas as they arrive.
        def reply_over_sse(conversation, model)
          response.headers["Content-Type"]  = "text/event-stream"
          response.headers["Cache-Control"] = "no-cache"

          reply = AssistantReply.new(
            conversation: conversation, model: model, web_search: web_search_param,
            user: current_huddle_user, cancelled_by: user_display_name(current_huddle_user)
          )

          message = reply.call do |delta|
            response.stream.write("data: #{ { delta: delta }.to_json }\n\n")
          end

          response.stream.write(sse_done(message, conversation))
        rescue ActionController::Live::ClientDisconnected, IOError
          # AssistantReply already persisted the partial on disconnect.
        ensure
          response.stream.close
        end

        # Tier 2 — cable. Enqueue the job; tokens arrive over the socket.
        def reply_over_cable(conversation, model)
          GetNextAiMessageJob.perform_later(conversation.id, model: model, user_id: current_huddle_user.id,
                                            web_search: web_search_param)
          head :accepted
        end

        # Tier 3 — JSON. Synchronous; returns the full assistant message.
        def reply_as_json(conversation, model)
          reply = AssistantReply.new(conversation: conversation, model: model, user: current_huddle_user,
                                     web_search: web_search_param)
          message = reply.call
          render json: { message: message_json(message), title: conversation.reload.title }
        end

        def sse_done(message, conversation)
          "data: #{ { done: true, message: message_json(message), title: conversation.reload.title }.to_json }\n\n"
        end

        def message_params
          params.require(:message).permit(:content)
        end
      end
    end
  end
end
