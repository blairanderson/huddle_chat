class ApplicationController < ActionController::Base
  helper_method :current_user, :current_team

  private

  # Minimal test-only auth: identify the user from an X-User-Id header
  # (integration tests) or the session. A real host would use its own auth.
  def current_user
    return @current_user if defined?(@current_user)
    id = request.headers["X-User-Id"] || session[:user_id]
    @current_user = id.present? ? User.find_by(id: id) : nil
  end

  # Test-only workspace scope: the host's "current team" (HuddleChat resource).
  def current_team
    return @current_team if defined?(@current_team)
    id = request.headers["X-Team-Id"] || session[:team_id]
    @current_team = id.present? ? Team.find_by(id: id) : nil
  end
end
