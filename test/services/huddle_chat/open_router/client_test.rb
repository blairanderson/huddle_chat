require "test_helper"

module HuddleChat
  module OpenRouter
    class ClientTest < ActiveSupport::TestCase
      COMPLETIONS_URL = "https://openrouter.ai/api/v1/chat/completions".freeze

      SSE_BODY = <<~SSE
        data: {"choices":[{"delta":{"content":"Hello"}}]}

        data: {"choices":[{"delta":{"content":" world"}}]}

        data: {"choices":[{"delta":{}}],"usage":{"prompt_tokens":10,"completion_tokens":5,"cost":0.0002}}

        data: [DONE]

      SSE

      test "stream_chat yields content deltas and returns usage" do
        stub_request(:post, COMPLETIONS_URL)
          .to_return(status: 200, body: SSE_BODY,
                     headers: { "Content-Type" => "text/event-stream" })

        deltas = []
        result = Client.new(api_key: "test-key")
          .stream_chat(messages: [ { role: "user", content: "hi" } ], model: "openai/gpt-4o-mini") do |d|
            deltas << d
          end

        assert_equal [ "Hello", " world" ], deltas
        assert_equal 10, result.usage.prompt_tokens
        assert_equal 5, result.usage.completion_tokens
        assert_in_delta 0.0002, result.usage.cost, 1e-9
        assert_equal [], result.annotations
      end

      ANNOTATED_SSE = <<~SSE
        data: {"choices":[{"delta":{"content":"Sources say","annotations":[{"type":"url_citation","url_citation":{"url":"https://a.example","title":"A"}}]}}]}

        data: {"choices":[{"delta":{"content":" hi","annotations":[{"type":"url_citation","url_citation":{"url":"https://a.example","title":"A"}},{"type":"url_citation","url_citation":{"url":"https://b.example","title":"B"}}]}}]}

        data: [DONE]

      SSE

      test "stream_chat collects url_citation annotations, deduped by URL" do
        stub_request(:post, COMPLETIONS_URL)
          .to_return(status: 200, body: ANNOTATED_SSE,
                     headers: { "Content-Type" => "text/event-stream" })

        result = Client.new(api_key: "k").stream_chat(messages: [], model: "m") { |_| }

        assert_equal %w[https://a.example https://b.example],
                     result.annotations.map { |a| a.dig("url_citation", "url") }
      end

      test "stream_chat attaches tools and merges extra body params without clobbering core keys" do
        stub = stub_request(:post, COMPLETIONS_URL).with do |req|
          body = JSON.parse(req.body)
          body["tools"] == [ { "type" => "openrouter:web_search" } ] &&
            body["reasoning"] == { "effort" => "high" } &&
            body["model"] == "real-model" &&
            body["stream"] == true
        end.to_return(status: 200, body: "data: [DONE]\n\n")

        Client.new(api_key: "k").stream_chat(
          messages: [], model: "real-model",
          tools: [ { type: "openrouter:web_search" } ],
          extra: { reasoning: { effort: "high" }, model: "sneaky-override", stream: false }
        ) { |_| }

        assert_requested(stub)
      end

      test "stream_chat sends auth + attribution headers and the user field" do
        stub = stub_request(:post, COMPLETIONS_URL)
          .with(headers: { "Authorization" => "Bearer test-key", "X-Title" => "MyApp" }) do |req|
            body = JSON.parse(req.body)
            body["stream"] == true && body["user"] == "abc123" && body["usage"] == { "include" => true }
          end
          .to_return(status: 200, body: "data: [DONE]\n\n")

        Client.new(api_key: "test-key", app_name: "MyApp", app_url: "http://x")
          .stream_chat(messages: [], model: "m", user: "abc123") { |_| }

        assert_requested(stub)
      end

      test "chat returns the full completion text" do
        stub_request(:post, COMPLETIONS_URL)
          .to_return(status: 200,
                     body: { choices: [ { message: { content: "A Title" } } ] }.to_json,
                     headers: { "Content-Type" => "application/json" })

        text = Client.new(api_key: "k").chat(messages: [], model: "m")
        assert_equal "A Title", text
      end

      test "models parses the data array" do
        stub_request(:get, "https://openrouter.ai/api/v1/models")
          .to_return(status: 200, body: { data: [ { "id" => "openai/gpt-4o-mini" } ] }.to_json)

        assert_equal [ { "id" => "openai/gpt-4o-mini" } ], Client.new(api_key: "k").models
      end

      test "stream_chat raises a typed error on a bad key (401)" do
        stub_request(:post, COMPLETIONS_URL)
          .to_return(status: 401, body: { error: { message: "No auth credentials found" } }.to_json)

        error = assert_raises(HuddleChat::OpenRouter::Error) do
          Client.new(api_key: "bad").stream_chat(messages: [], model: "m") { |_| }
        end
        assert_equal 401, error.status
        assert_match(/key/i, error.message)
        assert_match(/No auth credentials/, error.message)
      end

      test "chat raises a typed error on a rate limit (429)" do
        stub_request(:post, COMPLETIONS_URL).to_return(status: 429, body: "{}")
        error = assert_raises(HuddleChat::OpenRouter::Error) do
          Client.new(api_key: "k").chat(messages: [], model: "m")
        end
        assert_equal 429, error.status
      end

      test "models raises a typed error on a server error (500)" do
        stub_request(:get, "https://openrouter.ai/api/v1/models").to_return(status: 500, body: "boom")
        assert_raises(HuddleChat::OpenRouter::Error) { Client.new(api_key: "k").models }
      end
    end
  end
end
