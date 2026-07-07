require "test_helper"

module HuddleChat
  module Api
    module V1
      class ModelsControllerTest < ActionDispatch::IntegrationTest
        include ActiveJob::TestHelper

        MODELS_URL = "https://openrouter.ai/api/v1/models".freeze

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

        test "a fresh catalog serves straight from cache with no OpenRouter call" do
          assert_no_enqueued_jobs only: SyncModelsJob do
            get "/huddle_chat/api/v1/models", headers: auth
          end
          assert_response :success
          assert_not_requested(:get, MODELS_URL)
        end

        test "an empty catalog populates itself inline from OpenRouter" do
          Model.delete_all
          stub_request(:get, MODELS_URL).to_return(
            status: 200,
            body: { data: [
              { "id" => "anthropic/claude-sonnet-4", "name" => "Claude Sonnet 4",
                "context_length" => 200_000, "pricing" => { "prompt" => "0.000003", "completion" => "0.000015" } }
            ] }.to_json
          )

          get "/huddle_chat/api/v1/models", headers: auth
          assert_response :success
          slugs = JSON.parse(response.body).map { |m| m["slug"] }
          assert_equal [ "anthropic/claude-sonnet-4" ], slugs
        end

        test "a stale catalog serves cached models and refreshes in the background" do
          Model.update_all(synced_at: 2.days.ago)

          assert_enqueued_with(job: SyncModelsJob) do
            get "/huddle_chat/api/v1/models", headers: auth
          end
          assert_response :success
          slugs = JSON.parse(response.body).map { |m| m["slug"] }
          assert_includes slugs, "openai/gpt-4o-mini" # cached list still served
        end

        test "a failed inline sync degrades to an empty list instead of a 500" do
          Model.delete_all
          stub_request(:get, MODELS_URL).to_return(status: 500, body: "boom")

          get "/huddle_chat/api/v1/models", headers: auth
          assert_response :success
          assert_equal [], JSON.parse(response.body)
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
