require "test_helper"
require "open3"

# Host compatibility matrix. Boots the engine inside multiple real Rails host
# apps as subprocesses and asserts each one eager-loads in production — the
# exact path that surfaces load-time constant errors (missing ActionCable, an
# unresolvable user_class). This is the guardrail behind "mountable on ANY
# Rails app": if a host can't boot, this fails loudly.
#
# Hosts live under test/:
#   - dummy         — full stack: User + Team + ActionCable + workspace scope
#   - dummy_minimal — no User model, no ActionCable, personal-only
class HostBootMatrixTest < ActiveSupport::TestCase
  ENGINE_ROOT = File.expand_path("../..", __dir__)

  HOSTS = {
    "full stack (User + Team + ActionCable)" =>
      { dir: ENGINE_ROOT, gemfile: File.join(ENGINE_ROOT, "Gemfile") },
    "minimal (no User model, no ActionCable)" =>
      { dir: File.join(ENGINE_ROOT, "test/dummy_minimal"), gemfile: File.join(ENGINE_ROOT, "test/dummy_minimal/Gemfile") }
  }.freeze

  HOSTS.each do |label, cfg|
    test "#{label} eager-loads in production" do
      out = run_in_host(cfg, %(Rails.application.eager_load!; puts "EAGER_OK"),
                        "RAILS_ENV" => "production", "SECRET_KEY_BASE" => "x")
      assert_includes out, "EAGER_OK", "host failed to boot in production:\n#{out}"
    end
  end

  test "minimal host persists conversations with no user model and degrades owner_name" do
    script = <<~RUBY
      ActiveRecord::Schema.verbose = false
      ActiveRecord::MigrationContext.new("db/migrate").migrate
      convo = HuddleChat::Conversation.create!(title: "no-user host")
      convo.messages.create!(role: "user", content: "hi")
      raise "user_class should be nil" unless HuddleChat.user_class.nil?
      raise "owner_name should be nil"  unless convo.owner_name.nil?
      raise "not persisted"             unless convo.persisted?
      puts "NOUSER_OK"
    RUBY

    out = run_in_host(HOSTS["minimal (no User model, no ActionCable)"], script,
                      "DATABASE_URL" => "sqlite3::memory:")
    assert_includes out, "NOUSER_OK", out
  end

  private

  # Memoized bundle check so CI installs each host's gems at most once.
  @@bundled = {}

  def ensure_bundled(cfg)
    return if @@bundled[cfg[:gemfile]]
    Bundler.with_unbundled_env do
      env = { "BUNDLE_GEMFILE" => cfg[:gemfile] }
      ok = system(env, "bundle", "check", chdir: cfg[:dir], out: File::NULL, err: File::NULL)
      system(env, "bundle", "install", chdir: cfg[:dir], out: File::NULL, err: File::NULL) unless ok
    end
    @@bundled[cfg[:gemfile]] = true
  end

  def run_in_host(cfg, ruby, env = {})
    ensure_bundled(cfg)
    Bundler.with_unbundled_env do
      full_env = { "BUNDLE_GEMFILE" => cfg[:gemfile] }.merge(env)
      out, _status = Open3.capture2e(full_env, "bin/rails", "runner", ruby, chdir: cfg[:dir])
      out
    end
  end
end
