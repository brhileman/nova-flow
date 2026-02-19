# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    @your_projects = current_user.projects.order(:name)
    @other_projects = Project.where.not(id: @your_projects.select(:id)).order(:name)

    # For the sidebar (all projects split by membership)
    @projects = Project.all.order(:name)

    # Recently updated requests scoped to user's projects
    @recent_requests = Request.includes(:project)
                              .where(project: @your_projects)
                              .order(updated_at: :desc)
                              .limit(10)
  end
end
