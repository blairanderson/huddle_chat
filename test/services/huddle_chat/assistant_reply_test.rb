require "test_helper"

module HuddleChat
  class AssistantReplyTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    # Yields the given deltas, then returns a Result with the given usage.
    class FakeClient
      def initialize(deltas:, usage:, annotations: [])
        @deltas      = deltas
        @usage       = usage
        @annotations = annotations
      end

      def stream_chat(messages:, model:, user: nil, tools: nil, extra: nil)
        @messages = messages
        @tools    = tools
        @extra    = extra
        @deltas.each { |d| yield d }
        OpenRouter::Client::Result.new(usage: @usage, annotations: @annotations)
      end

      attr_reader :messages, :tools, :extra
    end

    # Yields one delta then aborts as if the client disconnected.
    class CancellingClient
      def stream_chat(messages:, model:, user: nil, tools: nil, extra: nil)
        yield "partial "
        raise HuddleChat::StreamCancelled
      end
    end

    # Fails partway through as if OpenRouter rejected the key.
    class FailingClient
      def stream_chat(messages:, model:, user: nil, tools: nil, extra: nil)
        raise HuddleChat::OpenRouter::Error.new(401, "OpenRouter rejected the API key (401).")
      end
    end

    def usage(prompt: 3, completion: 7, cost: 0.001)
      OpenRouter::Client::Usage.new(prompt_tokens: prompt, completion_tokens: completion, cost: cost)
    end

    test "persists a completed assistant message with usage and yields deltas" do
      convo  = conversations(:alice_private)
      client = FakeClient.new(deltas: [ "Hi ", "there" ], usage: usage)
      received = []

      message = AssistantReply.new(conversation: convo, model: "openai/gpt-4o-mini",
                                   user: users(:alice), client: client).call { |d| received << d }

      assert_equal [ "Hi ", "there" ], received
      assert_equal "Hi there", message.content
      assert_equal "assistant", message.role
      assert message.completed?
      assert_not message.cancelled?
      assert_equal 3, message.prompt_tokens
      assert_equal 7, message.completion_tokens
      assert_equal 1000, message.cost_micros # 0.001 USD -> micros
      assert_equal convo.resource_type, message.resource_type
      assert_equal convo.resource_id, message.resource_id
    end

    test "sends prior conversation history to the client" do
      convo  = conversations(:alice_private)
      client = FakeClient.new(deltas: [ "x" ], usage: usage)

      AssistantReply.new(conversation: convo, model: "m", client: client).call { |_| }

      assert_equal convo.messages.where(role: "user").first.content,
                   client.messages.find { |m| m[:role] == "user" }[:content]
    end

    test "persists partial content and cancellation metadata when aborted" do
      convo = conversations(:alice_private)

      message = AssistantReply.new(conversation: convo, model: "m",
                                   client: CancellingClient.new, cancelled_by: "alice").call { |_| }

      assert_equal "partial ", message.content
      assert message.cancelled?
      assert_not message.completed?
      assert_equal "alice", message.cancelled_by
    end

    test "persists the provider error instead of a silent empty reply" do
      convo = conversations(:alice_private)

      message = AssistantReply.new(conversation: convo, model: "m", client: FailingClient.new).call { |_| }

      assert_equal "", message.content
      assert_not message.completed?, "a failed reply must not be marked completed"
      assert_not message.cancelled?
      assert_match(/rejected the API key/, message.error)
    end

    test "does not autotitle when the reply errored" do
      untitled = Conversation.create!(user: users(:alice), resource: teams(:acme))

      assert_no_enqueued_jobs only: AutotitleConversationJob do
        AssistantReply.new(conversation: untitled, model: "m", client: FailingClient.new).call { |_| }
      end
    end

    test "attaches the web search server tool by default" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      AssistantReply.new(conversation: conversations(:alice_private), model: "m", client: client).call { |_| }

      assert_equal [ { type: "openrouter:web_search" } ], client.tools
    end

    test "per-message web_search: false removes the tool" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      AssistantReply.new(conversation: conversations(:alice_private), model: "m",
                         client: client, web_search: false).call { |_| }

      assert_nil client.tools
    end

    test "config web_search = false disables the tool even when the message asks for it" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      with_config(web_search: false) do
        AssistantReply.new(conversation: conversations(:alice_private), model: "m",
                           client: client, web_search: true).call { |_| }
      end

      assert_nil client.tools
    end

    test "web_search_options become the tool's parameters" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      with_config(web_search_options: { engine: "exa", max_results: 3 }) do
        AssistantReply.new(conversation: conversations(:alice_private), model: "m", client: client).call { |_| }
      end

      assert_equal [ { type: "openrouter:web_search", parameters: { engine: "exa", max_results: 3 } } ],
                   client.tools
    end

    test "fusion config attaches the fusion server tool" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      with_config(fusion: true, fusion_options: { max_tool_calls: 4 }) do
        AssistantReply.new(conversation: conversations(:alice_private), model: "m", client: client).call { |_| }
      end

      assert_includes client.tools, { type: "openrouter:fusion", parameters: { max_tool_calls: 4 } }
    end

    test "request_options pass through to the client verbatim" do
      client = FakeClient.new(deltas: [ "x" ], usage: usage)
      with_config(request_options: { reasoning: { effort: "high" } }) do
        AssistantReply.new(conversation: conversations(:alice_private), model: "m", client: client).call { |_| }
      end

      assert_equal({ reasoning: { effort: "high" } }, client.extra)
    end

    test "persists annotations returned by the client" do
      citation = { "type" => "url_citation", "url_citation" => { "url" => "https://a.example", "title" => "A" } }
      client = FakeClient.new(deltas: [ "x" ], usage: usage, annotations: [ citation ])

      message = AssistantReply.new(conversation: conversations(:alice_private), model: "m", client: client).call { |_| }

      assert_equal [ citation ], message.reload.annotations
    end

    test "updates the conversation last_message_at" do
      convo = conversations(:alice_private)
      client = FakeClient.new(deltas: [ "y" ], usage: usage)

      assert_changes -> { convo.reload.last_message_at } do
        AssistantReply.new(conversation: convo, model: "m", client: client).call { |_| }
      end
    end

    test "enqueues autotitle only for untitled conversations" do
      untitled = Conversation.create!(user: users(:alice), resource: teams(:acme))
      client   = FakeClient.new(deltas: [ "z" ], usage: usage)

      assert_enqueued_with(job: AutotitleConversationJob) do
        AssistantReply.new(conversation: untitled, model: "m", client: client).call { |_| }
      end
    end

    test "does not autotitle an already-titled conversation" do
      convo  = conversations(:alice_private) # has a title
      client = FakeClient.new(deltas: [ "z" ], usage: usage)

      assert_no_enqueued_jobs only: AutotitleConversationJob do
        AssistantReply.new(conversation: convo, model: "m", client: client).call { |_| }
      end
    end
  end
end
