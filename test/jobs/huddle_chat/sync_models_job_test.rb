require "test_helper"

module HuddleChat
  class SyncModelsJobTest < ActiveSupport::TestCase
    test "upserts the catalog and deactivates models no longer offered" do
      body = {
        data: [
          {
            "id" => "openai/gpt-4o-mini",
            "name" => "GPT-4o mini (v2)",
            "context_length" => 128_000,
            "pricing" => { "prompt" => "0.00000015", "completion" => "0.0000006" }
          }
        ]
      }.to_json

      stub_request(:get, "https://openrouter.ai/api/v1/models")
        .to_return(status: 200, body: body)

      SyncModelsJob.new.perform

      updated = Model.find_by(slug: "openai/gpt-4o-mini")
      assert_equal "GPT-4o mini (v2)", updated.name
      assert_equal 128_000, updated.context_length
      assert updated.active
      assert_not_nil updated.synced_at

      # A model present in fixtures but absent from the sync is deactivated.
      assert_not Model.find_by(slug: "anthropic/claude-3.5-haiku").active
    end
  end
end
