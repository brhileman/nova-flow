# frozen_string_literal: true

class RequestGroupsController < ApplicationController
  include RequestFiltering

  before_action :set_project
  before_action :set_request_group, only: [ :destroy, :update ]

  # POST /projects/:project_id/request_groups
  def create
    @request_group = @project.request_groups.build(request_group_params)
    @request_group.created_by = current_user

    if @request_group.save
      respond_to do |format|
        format.turbo_stream do
          if params[:source] == "kanban"
            render turbo_stream: turbo_stream.before(
              "kanban_add_section",
              partial: "projects/kanban_column",
              locals: { section: @request_group, requests: [], project: @project }
            )
          else
            render turbo_stream: turbo_stream.replace(
              "request_groups_options",
              partial: "request_groups/group_options",
              locals: { project: @project, selected_group_id: @request_group.id }
            )
          end
        end
        format.html { redirect_to @project, notice: "Group created successfully." }
        format.json { render json: @request_group, status: :created }
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { redirect_to @project, alert: @request_group.errors.full_messages.join(", ") }
        format.json { render json: { errors: @request_group.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  # PATCH /projects/:project_id/request_groups/:id
  def update
    if @request_group.update(request_group_params)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "kanban_column_header_#{@request_group.id}",
            partial: "projects/kanban_column_header",
            locals: { section: @request_group, project: @project, request_count: @request_group.requests.count }
          )
        end
        format.html { redirect_to @project, notice: "Section updated." }
        format.json { render json: @request_group }
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { redirect_to @project, alert: @request_group.errors.full_messages.join(", ") }
        format.json { render json: { errors: @request_group.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /projects/:project_id/request_groups/:id
  def destroy
    # Nullify all requests in this group before destroying
    moved_request_ids = @request_group.request_ids
    @request_group.requests.update_all(request_group_id: nil)
    @request_group.destroy

    respond_to do |format|
      format.turbo_stream do
        if params[:source] == "kanban"
          ungrouped = load_kanban_ungrouped_requests
          render turbo_stream: [
            turbo_stream.remove("kanban_column_#{@request_group.id}"),
            turbo_stream.replace(
              "kanban_column_ungrouped",
              partial: "projects/kanban_column",
              locals: { section: nil, requests: ungrouped, project: @project }
            )
          ]
        else
          render turbo_stream: turbo_stream.replace(
            "request_groups_options",
            partial: "request_groups/group_options",
            locals: { project: @project, selected_group_id: nil }
          )
        end
      end
      format.html { redirect_to @project, notice: "Group deleted." }
      format.json { head :no_content }
    end
  end

  # PATCH /projects/:project_id/request_groups/reorder
  def reorder
    group_ids = params[:group_ids] || []

    RequestGroup.transaction do
      group_ids.each_with_index do |id, index|
        RequestGroup.where(id: id, project: @project).update_all(position: index + 1)
      end
    end

    respond_to do |format|
      format.json { render json: { success: true } }
      format.turbo_stream { head :ok }
    end
  rescue StandardError => e
    respond_to do |format|
      format.json { render json: { error: e.message }, status: :unprocessable_entity }
      format.turbo_stream { head :unprocessable_entity }
    end
  end

  private

  def set_project
    @project = Project.find(params[:project_id])
  end

  def set_request_group
    @request_group = @project.request_groups.find(params[:id])
  end

  def request_group_params
    params.require(:request_group).permit(:name, :description)
  end

  def load_kanban_ungrouped_requests
    requests = @project.requests.where(request_group_id: nil)
    apply_kanban_filters(requests)
  end

  def apply_kanban_filters(requests)
    type_filters = Array(params[:type_filter]).select(&:present?)
    stage_filters = Array(params[:stage_filter]).select(&:present?)

    if type_filters.any?
      requests = requests.where(request_type: type_filters.map { |t| Request.request_types[t] }.compact)
    end

    if stage_filters.any?
      statuses = stage_filters.flat_map { |stage| RequestFiltering::STAGE_STATUS_MAP[stage] }.compact
      requests = requests.where(status: statuses) if statuses.any?
    end

    requests.order(position: :asc, created_at: :desc)
  end
end
