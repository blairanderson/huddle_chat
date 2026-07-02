class ApplicationController < ActionController::Base
  helper_method :current_user

  private

  # This host has no user model / no auth wired yet. current_user returns nil,
  # so the engine's API returns 401 and the SPA shell still renders — nothing
  # crashes despite user_class being an unresolvable string.
  def current_user
    nil
  end
end
