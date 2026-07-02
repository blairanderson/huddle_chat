# Minimal host: NO User model, NO ActionCable, NO workspace resource.
# Exercises the engine's nil-safe degradation — user_class is a string that
# never resolves, resource_method is unset (personal-only), streaming is SSE.
HuddleChat.configure do |c|
  c.parent_controller = "ApplicationController"
  c.user_method       = :current_user
  c.user_class        = "User"   # intentionally unresolvable in this host
  c.streaming         = :sse

  c.default_model     = "openai/gpt-4o-mini"
  c.app_name          = "HuddleChat (minimal)"
end
