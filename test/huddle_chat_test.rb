require "test_helper"

class HuddleChatTest < ActiveSupport::TestCase
  test "it has a version number" do
    assert HuddleChat::VERSION
  end

  test "user_class resolves the configured string class name" do
    assert_equal User, HuddleChat.user_class
  end

  test "user_method defaults to current_user derived from the user class" do
    assert_equal :current_user, HuddleChat.user_method
  end

  test "configure yields the module for host setup" do
    HuddleChat.configure { |c| assert_equal HuddleChat, c }
  end

  test "user_class is nil-safe when the configured name does not resolve" do
    original = HuddleChat.user_class
    HuddleChat.user_class = "TotallyMissingModel"

    assert_nil HuddleChat.user_class, "expected an unresolvable class name to degrade to nil, not raise"
    assert_equal :current_user, HuddleChat.user_method, "user_method must still derive safely"
  ensure
    HuddleChat.user_class = original
  end
end
