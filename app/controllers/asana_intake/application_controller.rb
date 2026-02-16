# frozen_string_literal: true

module AsanaIntake
  class ApplicationController < ::ApplicationController
    helper_method :current_project, :all_projects

    private

    def current_project
      return nil unless current_user

      @current_project ||= begin
        scope = current_user.projects.where(tool: :asana_intake)
        if session[:asana_intake_project_id]
          scope.find_by(id: session[:asana_intake_project_id]) || scope.first
        else
          scope.first
        end
      end
    end

    def all_projects
      return Project.none unless current_user
      @all_projects ||= current_user.projects.where(tool: :asana_intake).order(:name)
    end

    def require_project
      unless current_project
        redirect_to asana_intake_root_path, alert: "Please select a project first."
      end
    end
  end
end
