require "test_helper"

module HuddleChat
  class ConversationTest < ActiveSupport::TestCase
    test "owned_by scopes to a user's conversations" do
      results = Conversation.owned_by(users(:alice).id)
      assert_includes results, conversations(:alice_private)
      assert_includes results, conversations(:alice_published)
      assert_not_includes results, conversations(:bob_published_other_team)
    end

    test "published scope returns only shared conversations" do
      assert_includes Conversation.published, conversations(:alice_published)
      assert_not_includes Conversation.published, conversations(:alice_private)
    end

    test "library_for returns published conversations in the same resource" do
      lib = Conversation.library_for(teams(:acme))
      assert_includes lib, conversations(:alice_published)
      assert_not_includes lib, conversations(:alice_private)          # unpublished
      assert_not_includes lib, conversations(:bob_published_other_team) # other team
    end

    test "library_for returns none when resource is nil (personal-only mode)" do
      assert_empty Conversation.library_for(nil)
    end

    test "published? reflects published_at presence" do
      assert conversations(:alice_published).published?
      assert_not conversations(:alice_private).published?
    end

    test "readable_by? allows the creator regardless of publication" do
      assert conversations(:alice_private).readable_by?(user: users(:alice), resource: teams(:acme))
    end

    test "readable_by? allows same-workspace members once published" do
      assert conversations(:alice_published).readable_by?(user: users(:bob), resource: teams(:acme))
    end

    test "readable_by? denies non-owners of unpublished conversations" do
      assert_not conversations(:alice_private).readable_by?(user: users(:bob), resource: teams(:acme))
    end

    test "readable_by? denies members of a different workspace" do
      assert_not conversations(:alice_published).readable_by?(user: users(:bob), resource: teams(:globex))
    end

    test "destroying a conversation destroys its messages" do
      convo = conversations(:alice_private)
      assert_difference -> { Message.count }, -(convo.messages.count) do
        convo.destroy
      end
    end
  end
end
