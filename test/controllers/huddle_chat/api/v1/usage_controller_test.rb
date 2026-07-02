require "test_helper"

module HuddleChat
  module Api
    module V1
      class UsageControllerTest < ActionDispatch::IntegrationTest
        test "forbids non-admins" do
          get "/huddle_chat/api/v1/usage", headers: { "X-User-Id" => users(:alice).id.to_s }
          assert_response :forbidden
        end

        test "returns rollups for an admin" do
          get "/huddle_chat/api/v1/usage", headers: { "X-User-Id" => users(:admin).id.to_s }
          assert_response :success
          body = JSON.parse(response.body)

          assert_equal 800, body["totals"]["cost_micros"]  # 500 + 300 from fixtures
          assert body["by_model"].any? { |r| r["model_slug"] == "openai/gpt-4o-mini" }
          assert body["by_user"].is_a?(Array)
        end

        test "scopes to the workspace with scope=team" do
          get "/huddle_chat/api/v1/usage",
              params: { scope: "team" },
              headers: { "X-User-Id" => users(:admin).id.to_s, "X-Team-Id" => teams(:acme).id.to_s }
          assert_response :success
          assert_equal 800, JSON.parse(response.body)["totals"]["cost_micros"]
        end
      end
    end
  end
end
