require "test_helper"

module HuddleChat
  module Api
    module V1
      class ModelsControllerTest < ActionDispatch::IntegrationTest
        def auth(user = users(:alice))
          { "X-User-Id" => user.id.to_s }
        end

        test "index lists active models" do
          get "/huddle_chat/api/v1/models", headers: auth
          assert_response :success
          slugs = JSON.parse(response.body).map { |m| m["slug"] }
          assert_includes slugs, "openai/gpt-4o-mini"
          assert_not_includes slugs, "legacy/old-model" # inactive
        end

        test "index respects the available_models allowlist" do
          HuddleChat.available_models = [ "openai/gpt-4o-mini" ]
          get "/huddle_chat/api/v1/models", headers: auth
          slugs = JSON.parse(response.body).map { |m| m["slug"] }
          assert_equal [ "openai/gpt-4o-mini" ], slugs
        ensure
          HuddleChat.available_models = nil
        end

        test "requires authentication" do
          get "/huddle_chat/api/v1/models"
          assert_response :unauthorized
        end
      end
    end
  end
end
