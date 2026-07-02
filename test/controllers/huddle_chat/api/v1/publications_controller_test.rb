require "test_helper"

module HuddleChat
  module Api
    module V1
      class PublicationsControllerTest < ActionDispatch::IntegrationTest
        def auth(user)
          { "X-User-Id" => user.id.to_s, "X-Team-Id" => teams(:acme).id.to_s }
        end

        test "create publishes an owned conversation to the library" do
          convo = conversations(:alice_private)
          post "/huddle_chat/api/v1/conversations/#{convo.id}/publication", headers: auth(users(:alice))
          assert_response :success
          assert convo.reload.published?
          assert_equal "Alice", convo.published_by
        end

        test "destroy unpublishes an owned conversation" do
          convo = conversations(:alice_published)
          delete "/huddle_chat/api/v1/conversations/#{convo.id}/publication", headers: auth(users(:alice))
          assert_response :success
          assert_not convo.reload.published?
        end

        test "cannot publish someone else's conversation" do
          post "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}/publication",
               headers: auth(users(:bob))
          assert_response :not_found
        end
      end
    end
  end
end
