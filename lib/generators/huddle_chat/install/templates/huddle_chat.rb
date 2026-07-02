HuddleChat.configure do |c|
  # --- Host integration / auth (Blazer pattern) ---
  # Engine controllers inherit from this so host auth + current_user are in scope.
  c.parent_controller    = "ApplicationController"
  c.user_method          = :current_user   # called in host controller context
  c.user_class           = "User"          # class_name for belongs_to :user (nil-safe)
  c.user_name            = :name            # method on the user for display

  # Optional host authorization hook (renders/redirects unauthorized requests).
  # c.before_action_method = :require_huddle_access

  # Gates the admin usage dashboard.
  c.authorize_admin      = ->(user) { user.respond_to?(:admin?) && user.admin? }

  # --- Team / workspace scope (polymorphic resource) ---
  # Returns the current workspace (Team/Organization/Account/Project…).
  # Leave unset for personal-only mode (no cross-user team library).
  # c.resource_method    = :current_team

  # --- OpenRouter (single shared key, from encrypted credentials) ---
  c.openrouter_api_key   = Rails.application.credentials.dig(:openrouter, :api_key)
  c.default_model        = "openai/gpt-4o-mini"
  c.available_models     = nil              # nil = allow all; or an allowlist of slugs

  # --- Streaming transport (:auto | :sse | :cable | :off) ---
  c.streaming            = :auto

  # --- Attribution on openrouter.ai activity ---
  c.app_name             = "HuddleChat"
  c.app_url              = "https://your-host-app.example.com"
end
