require "test_helper"

module HuddleChat
  module Api
    module V1
      class SessionsControllerTest < ActionDispatch::IntegrationTest
        test "returns 401 JSON when there is no current user" do
          get "/huddle_chat/api/v1/session"
          assert_response :unauthorized
        end

        test "returns 200 with the user bootstrap payload when authenticated" do
          get "/huddle_chat/api/v1/session",
              headers: { "X-User-Id" => users(:alice).id.to_s }

          assert_response :success
          body = JSON.parse(response.body)
          assert_equal users(:alice).id, body["user"]["identifier"]
          assert_equal "Alice", body["user"]["name"]
          assert_equal "alice@example.com", body["user"]["email"]
          assert_equal false, body["is_admin"]
        end

        test "is_admin reflects the configured authorize_admin lambda" do
          get "/huddle_chat/api/v1/session",
              headers: { "X-User-Id" => users(:admin).id.to_s }

          assert_response :success
          assert JSON.parse(response.body)["is_admin"]
        end
      end
    end
  end
end
