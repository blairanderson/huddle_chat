HuddleChat.configure do |c|
  c.parent_controller = "ApplicationController"
  c.user_method       = :current_user
  c.user_class        = "User"
  c.user_name         = :name
  c.resource_method   = :current_team
  c.authorize_admin   = ->(u) { u.respond_to?(:admin?) && u.admin? }

  c.default_model     = "openai/gpt-4o-mini"
  c.default_prompts   = [ "Summarize this", "Draft an email" ]
  c.app_name          = "HuddleChat (dummy)"
  c.app_url           = "http://localhost:3000"
end
