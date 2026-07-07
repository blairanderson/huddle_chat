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

  # --- OpenRouter server tools + request passthrough ---
  # Web search: models search the live web when it helps (billed per search,
  # ~$0.005; folds into usage tracking). Users get a per-conversation toggle;
  # set false to remove the feature entirely.
  c.web_search           = true
  # c.web_search_options = { engine: "exa", max_results: 5 }

  # Fusion: a panel of models answers in parallel, a judge compares, and your
  # model synthesizes the final answer. Off by default (bills several calls).
  # c.fusion             = true
  # c.fusion_options     = { analysis_models: ["openai/gpt-4o", "google/gemini-2.0-flash-001"] }

  # Merged verbatim into every chat request body — use ANY OpenRouter feature:
  # c.request_options    = { reasoning: { effort: "high" }, provider: { sort: "throughput" } }

  # --- Streaming transport (:auto | :sse | :cable | :off) ---
  c.streaming            = :auto

  # --- Starter prompts on the empty / new-chat view ---
  # Clickable suggestions that open a new chat with the composer pre-filled.
  # c.default_prompts    = [
  #   "Summarize this document",
  #   "Draft a reply to this email",
  #   "Explain this code"
  # ]

  # --- Attribution on openrouter.ai activity ---
  c.app_name             = "HuddleChat"
  c.app_url              = "https://your-host-app.example.com"
end
