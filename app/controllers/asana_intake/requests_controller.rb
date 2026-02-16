# frozen_string_literal: true

module AsanaIntake
  class RequestsController < ApplicationController
    before_action :require_project, only: [ :index, :new, :create ]

    # GET /asana-intake/requests
    def index
      @requests = current_project.requests.where(source: :asana_intake)
      @current_filter = params[:filter] || "all"

      case @current_filter
      when "created_by_me"
        @requests = @requests.created_by_user(current_user)
      end

      @requests = @requests.order(created_at: :desc)
    end

    # GET /asana-intake/requests/:id
    def show
      @request = Request.find(params[:id])
    end

    # GET /asana-intake/requests/new
    def new
      @request = current_project.requests.build
    end

    # POST /asana-intake/requests
    def create
      @request = current_project.requests.build(request_params)
      @request.created_by = current_user
      @request.source = :asana_intake
      @request.planning_agent_id = session[:asana_intake_agent_id]
      @request.agent_model = session[:asana_intake_model]

      ActiveRecord::Base.transaction do
        if @request.save
          # Clear the intake session
          session.delete(:asana_intake_agent_id)
          session.delete(:asana_intake_original_input)
          session.delete(:asana_intake_model)

          # Create the plan record if plan content was provided
          if params[:plan_content].present?
            @request.plans.create!(
              content: params[:plan_content],
              created_by: current_user
            )

            # Extract structured data from the plan
            extracted = PlanExtractor.new(params[:plan_content]).extract
            @request.update!(extracted)
          end

          # Push to Asana if project is configured
          push_to_asana(@request, params[:plan_content]) if current_project.asana_configured?

          respond_to do |format|
            format.html { redirect_to asana_intake_request_path(@request), notice: "Request shaped successfully." }
            format.json { render json: { success: true, redirect_url: asana_intake_request_path(@request) } }
          end
        else
          respond_to do |format|
            format.html { render :new, status: :unprocessable_entity }
            format.json { render json: { success: false, errors: @request.errors.full_messages }, status: :unprocessable_entity }
          end
        end
      end
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.error "[Asana Intake] Request creation failed: #{e.message}"
      respond_to do |format|
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: { success: false, errors: [ e.message ] }, status: :unprocessable_entity }
      end
    rescue StandardError => e
      Rails.logger.error "[Asana Intake] Unexpected error: #{e.class} - #{e.message}"
      respond_to do |format|
        format.html { redirect_to new_asana_intake_request_path, alert: "Failed to create request. Please try again." }
        format.json { render json: { success: false, errors: [ "An unexpected error occurred." ] }, status: :internal_server_error }
      end
    end

    private

    def require_project
      unless current_project
        redirect_to asana_intake_root_path, alert: "No project found. Please select a project first."
      end
    end

    def request_params
      params.require(:request).permit(:original_input)
    end

    def push_to_asana(request, plan_content)
      result = ::Asana::TaskCreator.new(
        project: current_project,
        request: request,
        plan_content: plan_content || request.latest_plan&.content
      ).create_task

      request.update!(
        asana_task_gid: result[:gid],
        asana_task_url: result[:url]
      )

      Rails.logger.info "[Asana Intake] Pushed request #{request.id} to Asana: #{result[:url]}"
    rescue ::Asana::Client::Error => e
      Rails.logger.error "[Asana Intake] Failed to push to Asana: #{e.message}"
      # Don't fail the request creation — save locally even if Asana push fails
    end
  end
end
