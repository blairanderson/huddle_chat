module HuddleChat
  module Api
    module V1
      class ConversationsController < BaseController
        before_action :set_conversation, only: %i[show update destroy]

        # GET /conversations?scope=mine|team
        def index
          conversations =
            if params[:scope] == "team"
              Conversation.library_for(current_huddle_resource)
            else
              Conversation.owned_by(current_huddle_user.id)
            end

          conversations = conversations.order(last_message_at: :desc, created_at: :desc)
          render json: conversations.map { |c| conversation_json(c) }
        end

        # GET /conversations/:id — owner, or published within the same resource.
        def show
          unless @conversation.readable_by?(user: current_huddle_user, resource: current_huddle_resource)
            return head :not_found
          end
          render json: conversation_json(@conversation, include_messages: true)
        end

        # POST /conversations — stamped with the current user + workspace scope.
        def create
          conversation = Conversation.new(conversation_params)
          stamp_owner(conversation)
          conversation.save!
          render json: conversation_json(conversation), status: :created
        end

        def update
          return head :not_found unless owner?(@conversation)
          @conversation.update!(conversation_params)
          render json: conversation_json(@conversation)
        end

        def destroy
          return head :not_found unless owner?(@conversation)
          @conversation.destroy
          head :no_content
        end

        private

        def set_conversation
          @conversation = Conversation.find_by(id: params[:id])
          head :not_found unless @conversation
        end

        def owner?(conversation)
          conversation && conversation.user_id == current_huddle_user.id
        end

        def conversation_params
          params.fetch(:conversation, {}).permit(:title)
        end
      end
    end
  end
end
