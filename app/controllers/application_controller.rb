class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :require_authentication

  # Get the current authenticated user from session
  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end
  helper_method :current_user

  # Get the current project from session, scoped to user's projects
  def current_project
    return nil unless current_user

    @current_project ||= begin
      if session[:current_project_id]
        current_user.projects.find_by(id: session[:current_project_id]) || current_user.projects.first
      else
        current_user.projects.first
      end
    end
  end
  helper_method :current_project

  # Helper to get all projects the user is a member of
  def all_projects
    return Project.none unless current_user
    @all_projects ||= current_user.projects.where(tool: :nova_flow).order(:name)
  end
  helper_method :all_projects

  private

  def require_authentication
    unless current_user
      redirect_to login_path
    end
  end
end
