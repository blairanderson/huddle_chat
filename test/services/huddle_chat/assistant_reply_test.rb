require "test_helper"

module HuddleChat
  class AssistantReplyTest < ActiveSupport::TestCase
    include ActiveJob::TestHelper

    # Yields the given deltas, then returns the given usage.
    class FakeClient
      def initialize(deltas:, usage:)
        @deltas = deltas
        @usage  = usage
      end

      def stream_chat(messages:, model:, user: nil)
        @messages = messages
        @deltas.each { |d| yield d }
        @usage
      end

      attr_reader :messages
    end

    # Yields one delta then aborts as if the client disconnected.
    class CancellingClient
      def stream_chat(messages:, model:, user: nil)
        yield "partial "
        raise HuddleChat::StreamCancelled
      end
    end

    # Fails partway through as if OpenRouter rejected the key.
    class FailingClient
      def stream_chat(messages:, model:, user: nil)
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
