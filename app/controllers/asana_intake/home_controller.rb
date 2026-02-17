# frozen_string_literal: true

module AsanaIntake
  class HomeController < ApplicationController
    def index
      @projects = all_projects
      @recent_requests = IntakeRequest.where(intake_project: all_projects)
                                      .includes(:intake_project)
                                      .order(updated_at: :desc)
                                      .limit(10)
    end
  end
end
