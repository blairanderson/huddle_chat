require "test_helper"

module HuddleChat
  class AutotitleConversationJobTest < ActiveSupport::TestCase
    test "titles a conversation from its first message" do
      convo = conversations(:alice_private)

      stub_request(:post, "https://openrouter.ai/api/v1/chat/completions")
        .to_return(status: 200,
                   body: { choices: [ { message: { content: "  \"Greeting Chat\" " } } ] }.to_json,
                   headers: { "Content-Type" => "application/json" })

      AutotitleConversationJob.new.perform(convo)

      assert_equal "Greeting Chat", convo.reload.title
    end
  end
end
