# frozen_string_literal: true

module AsanaIntake
  class ProjectsController < ApplicationController
    before_action :set_project, except: [ :new, :create ]

    def new
      @project = Project.new(tool: :asana_intake, default_branch: "main")
      fetch_asana_workspaces
    end

    def create
      @project = Project.new(project_params)
      @project.tool = :asana_intake
      @project.environment_configured = true

      if @project.save
        @project.add_member(current_user)
        add_collaborators
        session[:asana_intake_project_id] = @project.id
        redirect_to asana_intake_project_path(@project), notice: "Project created successfully."
      else
        fetch_asana_workspaces
        render :new, status: :unprocessable_entity
      end
    end

    def show
      @requests = @project.requests.where(source: :asana_intake)
      @current_filter = params[:filter] || "all"

      case @current_filter
      when "drafts"
        @requests = @requests.where(asana_task_gid: [ nil, "" ])
      when "created_by_me"
        @requests = @requests.created_by_user(current_user)
      end

      @requests = @requests.order(created_at: :desc)
    end

    def select
      session[:asana_intake_project_id] = @project.id
      redirect_to asana_intake_root_path, notice: "Switched to #{@project.name}"
    end

    # GET /asana-intake/projects/:id/asana_settings
    def asana_settings
      fetch_asana_workspaces
      render layout: false
    end

    # POST /asana-intake/projects/:id/asana_settings
    def update_asana_settings
      @project.update!(
        asana_workspace_gid: params[:asana_workspace_gid],
        asana_project_gid: params[:asana_project_gid]
      )

      fetch_asana_workspaces
      render :asana_settings, layout: false
    end

    # GET /asana-intake/projects/:id/context
    def context
      render layout: false
    end

    # POST /asana-intake/projects/:id/context
    def save_context
      @project.update!(context_docs: params[:context_docs])

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "context_save_status",
            html: '<span class="text-emerald-400 text-sm">Saved!</span>'.html_safe
          )
        end
        format.html { redirect_to asana_intake_project_path(@project), notice: "Context saved." }
      end
    end

    private

    def set_project
      @project = Project.find(params[:id])
    end

    def project_params
      params.require(:project).permit(
        :name, :repo_url, :default_branch,
        :asana_workspace_gid, :asana_project_gid
      )
    end

    def fetch_asana_workspaces
      @asana_projects = []
      @workspace_name = nil

      if ENV["ASANA_ACCESS_TOKEN"].present?
        begin
          client = ::Asana::Client.new
          workspaces = client.list_workspaces

          # Auto-select the single workspace
          if workspaces.length == 1
            ws = workspaces.first
            @workspace_gid = ws["gid"]
            @workspace_name = ws["name"]
            @project.asana_workspace_gid = @workspace_gid if @project&.asana_workspace_gid.blank?
          end

          workspace_gid = @project&.asana_workspace_gid || @workspace_gid
          if workspace_gid.present?
            @asana_projects = client.list_projects(workspace_gid: workspace_gid)
          end
        rescue ::Asana::Client::Error => e
          flash.now[:alert] = "Asana API error: #{e.message}"
        end
      end
    end

    def add_collaborators
      emails = params[:collaborator_emails]&.reject(&:blank?) || []
      emails.each do |email|
        email = email.strip.downcase
        next unless email.end_with?("@launchpadlab.com")

        user = User.find_by(email: email)
        unless user
          user = User.create!(
            email: email,
            name: email.split("@").first.titleize
          )
        end
        @project.add_member(user) unless @project.member?(user)
      end
    end
  end
end
