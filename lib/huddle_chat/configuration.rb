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

  # --- Attribution on openrouter.ai activity ---
  mattr_accessor :app_name,            default: "HuddleChat"
  mattr_accessor :app_url

  # --- Streaming transport negotiation ---
  mattr_accessor :streaming,           default: :auto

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
