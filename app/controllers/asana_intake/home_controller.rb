# frozen_string_literal: true

module AsanaIntake
  class HomeController < ApplicationController
    def index
      @projects = all_projects
      @recent_requests = Request.where(source: :asana_intake)
                                .where(project: all_projects)
                                .includes(:project)
                                .order(updated_at: :desc)
                                .limit(10)
    end
  end
end
