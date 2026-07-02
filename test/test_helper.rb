# Configure Rails Environment
ENV["RAILS_ENV"] = "test"

require_relative "../test/dummy/config/environment"
ActiveRecord::Migrator.migrations_paths = [ File.expand_path("../test/dummy/db/migrate", __dir__) ]
ActiveRecord::Migrator.migrations_paths << File.expand_path("../db/migrate", __dir__)
require "rails/test_help"
require "webmock/minitest"

# All OpenRouter HTTP is stubbed in tests; block accidental real calls.
WebMock.disable_net_connect!

# Load fixtures from the engine
if ActiveSupport::TestCase.respond_to?(:fixture_paths=)
  ActiveSupport::TestCase.fixture_paths = [ File.expand_path("fixtures", __dir__) ]
  ActionDispatch::IntegrationTest.fixture_paths = ActiveSupport::TestCase.fixture_paths
  ActiveSupport::TestCase.file_fixture_path = File.expand_path("fixtures", __dir__) + "/files"

  # Map top-level fixture files to the engine's namespaced models so tests can
  # use short accessors (conversations(:x)) against the huddle_chat_* tables.
  ActiveSupport::TestCase.set_fixture_class(
    conversations: "HuddleChat::Conversation",
    messages:      "HuddleChat::Message",
    models:        "HuddleChat::Model"
  )

  ActiveSupport::TestCase.fixtures :all
end
