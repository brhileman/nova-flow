# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    # All projects for the sidebar
    @projects = Project.all.order(:name)

    # Recently updated requests across all projects (for the table)
    @recent_requests = Request.includes(:project)
                              .order(updated_at: :desc)
                              .limit(10)

    # Recently active projects (up to 3) — projects with most recent request activity
    @recent_projects = Project.joins(:requests)
                              .select("projects.*, MAX(requests.updated_at) AS last_request_activity")
                              .group("projects.id")
                              .order("last_request_activity DESC")
                              .limit(3)
  end
end
