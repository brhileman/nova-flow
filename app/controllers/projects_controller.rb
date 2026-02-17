# frozen_string_literal: true

class ProjectsController < ApplicationController
  include RequestFiltering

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
    @current_view = params[:view] || "all_requests"
    @requests = @project.requests
    @current_filter = params[:filter] || "all"

    # Apply preset filters (needs_action, in_review, etc.)
    case @current_filter
    when "needs_action"
      @requests = @requests.needs_action
    when "in_review"
      @requests = @requests.in_review
    when "created_by_me"
      @requests = @requests.created_by_user(current_user)
    end

    if @current_view == "planning"
      load_kanban_data
    else
      # Apply column sorting and inline filters (type, stage)
      @requests = apply_request_sorting_and_filtering(@requests)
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

  def load_kanban_data
    @type_filters = Array(params[:type_filter]).select(&:present?)
    @stage_filters = Array(params[:stage_filter]).select(&:present?)
    @priority_filters = Array(params[:priority_filter]).select(&:present?)

    base_requests = @requests
    base_requests = apply_kanban_type_filter(base_requests)
    base_requests = apply_kanban_stage_filter(base_requests)
    base_requests = apply_kanban_priority_filter(base_requests)

    @sections = @project.request_groups.ordered
    @ungrouped_requests = base_requests.where(request_group_id: nil)
                                       .order(position: :asc, created_at: :desc)

    @section_requests = {}
    @sections.each do |section|
      @section_requests[section.id] = base_requests.where(request_group_id: section.id)
                                                    .order(position: :asc, created_at: :desc)
    end
  end

  def apply_kanban_type_filter(requests)
    return requests unless @type_filters.any?

    requests.where(request_type: @type_filters.map { |t| Request.request_types[t] }.compact)
  end

  def apply_kanban_stage_filter(requests)
    return requests unless @stage_filters.any?

    statuses = @stage_filters.flat_map { |stage| RequestFiltering::STAGE_STATUS_MAP[stage] }.compact
    statuses.any? ? requests.where(status: statuses) : requests
  end

  def apply_kanban_priority_filter(requests)
    return requests unless @priority_filters.any?

    requests.where(priority: @priority_filters.map { |p| Request.priorities[p] }.compact)
  end
end
