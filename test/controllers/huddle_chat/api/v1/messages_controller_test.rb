require "test_helper"

module HuddleChat
  module Api
    module V1
      class MessagesControllerTest < ActionDispatch::IntegrationTest
        include ActiveJob::TestHelper

        SSE_BODY = <<~SSE
          data: {"choices":[{"delta":{"content":"Hello"}}]}

          data: {"choices":[{"delta":{"content":" there"}}]}

          data: {"choices":[{"delta":{}}],"usage":{"prompt_tokens":4,"completion_tokens":2,"cost":0.0001}}

          data: [DONE]

        SSE

        def auth(user = users(:alice))
          { "X-User-Id" => user.id.to_s, "X-Team-Id" => teams(:acme).id.to_s }
        end

        def stub_openrouter
          stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
            .to_return(status: 200, body: SSE_BODY, headers: { "Content-Type" => "text/event-stream" })
        end

        def post_message(headers: {}, params: {})
          post "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}/messages",
               params: { message: { content: "Hi" } }.merge(params),
               headers: auth.merge(headers)
        end

        test "JSON transport returns the completed assistant message" do
          stub_openrouter
          assert_difference -> { Message.where(role: "assistant").count }, 1 do
            post_message(headers: { "Accept" => "application/json" })
          end
          assert_response :success
          body = JSON.parse(response.body)
          assert_equal "Hello there", body["message"]["content"]
          assert_equal 4, body["message"]["prompt_tokens"]
        end

        test "SSE transport streams deltas then a done event" do
          stub_openrouter
          post_message(headers: { "Accept" => "text/event-stream" })
          assert_response :success
          assert_equal "text/event-stream", response.media_type
          assert_includes response.body, %({"delta":"Hello"})
          assert_includes response.body, %("done":true)
        end

        test "cable transport enqueues the job and returns 202" do
          assert_enqueued_with(job: GetNextAiMessageJob) do
            post_message(params: { transport: "cable" })
          end
          assert_response :accepted
        end

        test "attaches the web search server tool to the OpenRouter request by default" do
          stub = stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
            .with { |req| JSON.parse(req.body)["tools"] == [ { "type" => "openrouter:web_search" } ] }
            .to_return(status: 200, body: SSE_BODY, headers: { "Content-Type" => "text/event-stream" })

          post_message(headers: { "Accept" => "application/json" })
          assert_requested(stub)
        end

        test "web_search: false param removes the tool for that message" do
          stub = stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
            .with { |req| !JSON.parse(req.body).key?("tools") }
            .to_return(status: 200, body: SSE_BODY, headers: { "Content-Type" => "text/event-stream" })

          post_message(headers: { "Accept" => "application/json" }, params: { web_search: false })
          assert_requested(stub)
        end

        test "persists the user message before replying" do
          stub_openrouter
          assert_difference -> { Message.where(role: "user").count }, 1 do
            post_message(headers: { "Accept" => "application/json" })
          end
        end

        test "non-owner cannot post to a conversation" do
          stub_openrouter
          post "/huddle_chat/api/v1/conversations/#{conversations(:alice_private).id}/messages",
               params: { message: { content: "Hi" } },
               headers: { "X-User-Id" => users(:bob).id.to_s, "Accept" => "application/json" }
          assert_response :not_found
        end
      end
    end
  end
end
