require "test_helper"

module HuddleChat
  module Api
    module V1
      class ConversationsControllerTest < ActionDispatch::IntegrationTest
        def auth(user, team: teams(:acme))
          { "X-User-Id" => user.id.to_s, "X-Team-Id" => team.id.to_s }
        end

        test "index defaults to the current user's conversations" do
          get "/huddle_chat/api/v1/conversations", headers: auth(users(:alice))
          assert_response :success
          ids = JSON.parse(response.body).map { |c| c["id"] }
          assert_includes ids, conversations(:alice_private).id
          assert_not_includes ids, conversations(:bob_published_other_team).id
        end

        test "index scope=team returns the workspace library" do
          get "/huddle_chat/api/v1/conversations", params: { scope: "team" }, headers: auth(users(:bob))
          assert_response :success
          ids = JSON.parse(response.body).map { |c| c["id"] }
          assert_includes ids, conversations(:alice_published).id      # published in acme
          assert_not_includes ids, conversations(:alice_private).id    # unpublished
        end

        test "show returns messages for the owner" do
          get "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}", headers: auth(users(:alice))
          assert_response :success
          assert JSON.parse(response.body)["messages"].present?
        end

        test "show 404s a non-owner private conversation" do
          get "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}", headers: auth(users(:bob))
          assert_response :not_found
        end

        test "show allows a same-workspace member to read a published conversation" do
          get "/huddle_chat/api/v1/conversations/#{conversations(:alice_published).id}", headers: auth(users(:bob))
          assert_response :success
        end

        test "create stamps the current user and workspace" do
          assert_difference -> { Conversation.count }, 1 do
            post "/huddle_chat/api/v1/conversations",
                 params: { conversation: { title: "New" } }, headers: auth(users(:alice))
          end
          assert_response :created
          convo = Conversation.order(:id).last
          assert_equal users(:alice).id, convo.user_id
          assert_equal "Team", convo.resource_type
          assert_equal teams(:acme).id, convo.resource_id
        end

        test "destroy removes an owned conversation" do
          convo = conversations(:alice_private)
          assert_difference -> { Conversation.count }, -1 do
            delete "/huddle_chat/api/v1/conversations/#{convo.id}", headers: auth(users(:alice))
          end
          assert_response :no_content
        end

        test "destroy 404s a non-owner" do
          delete "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}", headers: auth(users(:bob))
          assert_response :not_found
        end

        test "requires authentication" do
          get "/huddle_chat/api/v1/conversations"
          assert_response :unauthorized
        end
      end
    end
  end
end
