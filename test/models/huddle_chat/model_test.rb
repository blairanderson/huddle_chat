require "test_helper"

module HuddleChat
  class ModelTest < ActiveSupport::TestCase
    test "slug is required and unique" do
      dup = Model.new(slug: models(:gpt4o_mini).slug)
      assert_not dup.valid?
      assert_includes dup.errors[:slug], "has already been taken"
    end

    test "active scope excludes retired models" do
      assert_includes Model.active, models(:gpt4o_mini)
      assert_not_includes Model.active, models(:retired_model)
    end

    test "allowed returns all models when no allowlist is configured" do
      HuddleChat.available_models = nil
      assert_equal Model.count, Model.allowed.count
    end

    test "allowed filters to the configured allowlist" do
      HuddleChat.available_models = [ "openai/gpt-4o-mini" ]
      slugs = Model.allowed.pluck(:slug)
      assert_equal [ "openai/gpt-4o-mini" ], slugs
    ensure
      HuddleChat.available_models = nil
    end
  end
end
