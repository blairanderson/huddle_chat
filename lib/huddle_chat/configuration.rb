require "active_support/core_ext/module/attribute_accessors"
require "active_support/core_ext/string/inflections"

# Host-facing configuration for the HuddleChat engine.
#
# Mirrors Blazer's module-level settings design: the host app calls
# `HuddleChat.configure { |c| ... }` in an initializer, where `c` is this
# module. Settings have sane defaults; `user_class` / `user_method` are
# resolved lazily and nil-safely so the engine works even when the host
# ships no `User` model.
module HuddleChat
  # --- Host integration / auth (Blazer pattern) ---
  mattr_accessor :parent_controller,   default: "ActionController::Base"
  mattr_writer   :user_method
  mattr_writer   :user_class
  mattr_accessor :user_name,           default: :name
  mattr_accessor :before_action_method
  mattr_accessor :authorize_admin,     default: ->(_user) { false }

  # --- Team / workspace scope (polymorphic resource) ---
  mattr_accessor :resource_method

  # --- OpenRouter (single shared key, from host credentials — never ENV) ---
  mattr_accessor :openrouter_api_key
  mattr_accessor :default_model,       default: "openai/gpt-4o-mini"
  mattr_accessor :available_models,    default: nil

  # --- OpenRouter server tools + request passthrough ---
  # web_search: attaches OpenRouter's `openrouter:web_search` server tool so
  # models can search the live web when they decide it helps (billed per
  # search on the shared key; the cost folds into usage tracking). Users can
  # still turn it off per-conversation from the composer; `false` removes the
  # feature entirely.
  mattr_accessor :web_search,          default: true
  # Options for the web_search tool, e.g. { engine: "exa", max_results: 5,
  # allowed_domains: [...] }. See openrouter.ai/docs server-tools/web-search.
  mattr_accessor :web_search_options,  default: {}
  # fusion: attaches the `openrouter:fusion` server tool — a panel of models
  # answers in parallel, a judge compares, and your model synthesizes. Off by
  # default (each invocation bills several model calls).
  mattr_accessor :fusion,              default: false
  # Options for the fusion tool, e.g. { analysis_models: [...], max_tool_calls: 4 }.
  mattr_accessor :fusion_options,      default: {}
  # request_options: merged verbatim into every chat/completions request body,
  # so hosts can use ANY OpenRouter feature without waiting for a wrapper —
  # e.g. { reasoning: { effort: "high" }, provider: { sort: "throughput" } }.
  # Core keys (model, messages, stream) always win over this hash.
  mattr_accessor :request_options,     default: {}

  # --- Attribution on openrouter.ai activity ---
  mattr_accessor :app_name,            default: "HuddleChat"
  mattr_accessor :app_url

  # --- Streaming transport negotiation ---
  mattr_accessor :streaming,           default: :auto

  # --- Starter prompts shown on the empty / new-chat view ---
  # An array of strings; each renders as a clickable suggestion that opens a new
  # chat with the composer pre-filled. Empty array => no suggestions.
  mattr_accessor :default_prompts,     default: []

  # mattr_writer leaves the class variables undefined until first written;
  # initialize them so the lazy resolvers below can read them safely.
  @@user_class  = nil
  @@user_method = nil

  class << self
    def configure
      yield self
    end

    # Lazy, nil-safe resolution — works even when no User model exists.
    #
    # A configured String (e.g. "User") is resolved with safe_constantize, so a
    # host that names a class it hasn't defined yet — or has no user model at
    # all — degrades to nil instead of raising `uninitialized constant`. The
    # resolved Class is cached once available; an unresolved name stays nil and
    # is retried on the next call (so autoloaded models resolve eventually).
    def user_class
      current = @@user_class
      return current if current.is_a?(Class)

      name = current.is_a?(String) ? current : "User"
      resolved = name.safe_constantize
      @@user_class = resolved if resolved
      resolved
    end

    # Defaults to :current_user, derived from the user class (Blazer-style).
    def user_method
      @@user_method ||= :"current_#{(user_class&.name || "User").demodulize.underscore}"
    end
  end
end
