require "test_helper"

module HuddleChat
  class AppControllerTest < ActionDispatch::IntegrationTest
    test "renders the SPA shell with a bootstrap payload for a signed-in user" do
      get "/huddle_chat", headers: { "X-User-Id" => users(:alice).id.to_s }
      assert_response :success
      assert_includes response.body, "huddle-chat-root"
      assert_includes response.body, "window.HUDDLE_CHAT"
      assert_match %r{huddle_chat/huddle_chat-\w+\.js}, response.body
      assert_includes response.body, %("name":"Alice")
    end

    test "bootstrap includes configured default prompts" do
      get "/huddle_chat", headers: { "X-User-Id" => users(:alice).id.to_s }
      assert_response :success
      assert_includes response.body, %("default_prompts":["Summarize this","Draft an email"])
    end

    test "bootstrap exposes the web_search capability flag" do
      get "/huddle_chat", headers: { "X-User-Id" => users(:alice).id.to_s }
      assert_includes response.body, %("web_search":true)

      with_config(web_search: false) do
        get "/huddle_chat", headers: { "X-User-Id" => users(:alice).id.to_s }
        assert_includes response.body, %("web_search":false)
      end
    end

    test "client-side routes fall through to the shell" do
      get "/huddle_chat/c/123", headers: { "X-User-Id" => users(:alice).id.to_s }
      assert_response :success
      assert_includes response.body, "huddle-chat-root"
    end

    test "renders for anonymous users with a null user in the bootstrap" do
      get "/huddle_chat"
      assert_response :success
      assert_includes response.body, %("user":null)
    end
  end
end
