# frozen_string_literal: true

class ProjectsController < ApplicationController
  before_action :set_project, only: [ :show, :select, :context ]

  def new
    @project = Project.new(default_branch: "main")
  end

  def create
    @project = Project.new(project_params)
    @project.environment_configured = true

    if @project.save
      @project.add_member(current_user)
      session[:current_project_id] = @project.id
      redirect_to project_path(@project), notice: "Project created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @requests = @project.requests
    @current_filter = params[:filter] || "all"

    # Apply filters based on params (same logic as RequestsController)
    case @current_filter
    when "needs_action"
      @requests = @requests.needs_action.order(created_at: :desc)
    when "in_review"
      @requests = @requests.in_review.order(created_at: :desc)
    when "created_by_me"
      @requests = @requests.created_by_user(current_user).order(created_at: :desc)
    else
      # "all" filter - use manual position ordering for drag-and-drop
      @requests = @requests.ordered_by_position
    end

    # Set current project in session when viewing a project page
    session[:current_project_id] = @project.id
  end

  def select
    session[:current_project_id] = @project.id
    redirect_back(fallback_location: root_path, notice: "Switched to #{@project.name}")
  end

  # GET /projects/:id/context - Show context editor (via Turbo Frame)
  # POST /projects/:id/context - Save context
  def context
    if request.post?
      @project.update!(context_docs: params[:context_docs])

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.update("context_save_status", html: '<span class="text-emerald-400 text-sm">Saved!</span>'.html_safe),
            turbo_stream.replace("context_link", partial: "context_link", locals: { project: @project })
          ]
        end
        format.html { redirect_to @project, notice: "Project context saved." }
      end
    else
      # GET - render the editor
      render layout: false
    end
  end

  private

  def set_project
    @project = Project.find(params[:id])
  end

  def project_params
    params.require(:project).permit(:name, :repo_url, :default_branch)
  end
end
