require "test_helper"

module HuddleChat
  class MessageTest < ActiveSupport::TestCase
    test "role must be one of the allowed values" do
      msg = Message.new(conversation: conversations(:alice_private), role: "robot")
      assert_not msg.valid?
      assert_includes msg.errors[:role], "is not included in the list"
    end

    test "assistant_messages scope filters by role" do
      assert_includes Message.assistant_messages, messages(:alice_assistant_msg)
      assert_not_includes Message.assistant_messages, messages(:alice_user_msg)
    end

    test "owner_name resolves through the user association" do
      assert_equal "Alice", messages(:alice_user_msg).owner_name
    end

    test "usage_totals aggregates tokens and cost for a relation" do
      totals = Message.all.usage_totals
      # sum across all fixture messages with usage
      assert_equal 15, totals[:prompt_tokens]      # 10 + 5
      assert_equal 35, totals[:completion_tokens]  # 20 + 15
      assert_equal 800, totals[:cost_micros]       # 500 + 300
      assert_equal 3, totals[:count]
    end

    test "usage_totals scopes to a resource" do
      totals = Message.in_resource("Team", teams(:acme).id).assistant_messages.usage_totals
      assert_equal 800, totals[:cost_micros]
      assert_equal 2, totals[:count]
    end

    test "completed? and cancelled? reflect timestamps" do
      assert messages(:alice_assistant_msg).completed?
      assert_not messages(:alice_assistant_msg).cancelled?
    end
  end
end
