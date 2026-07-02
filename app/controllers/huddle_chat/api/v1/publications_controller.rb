module HuddleChat
  module Api
    module V1
      # Share / unshare a conversation to the workspace team library. Only the
      # creator may publish; the resource scope is fixed at creation time.
      class PublicationsController < BaseController
        def create
          conversation = owned.find_by(id: params[:conversation_id])
          return head :not_found unless conversation

          conversation.update!(
            published_at: Time.current,
            published_by: user_display_name(current_huddle_user)
          )
          render json: conversation_json(conversation)
        end

        def destroy
          conversation = owned.find_by(id: params[:conversation_id])
          return head :not_found unless conversation

          conversation.update!(published_at: nil, published_by: nil)
          render json: conversation_json(conversation)
        end

        private

        def owned
          Conversation.owned_by(current_huddle_user.id)
        end
      end
    end
  end
end
