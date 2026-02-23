# frozen_string_literal: true

module AsanaIntake
  class RequestsController < ApplicationController
    before_action :require_project, only: [ :index, :new, :create ]
    before_action :set_request, only: [ :show, :comment, :poll, :update_plan, :send_to_asana ]

    # GET /asana-intake/requests
    def index
      @requests = current_project.intake_requests
      @current_filter = params[:filter] || "all"

      case @current_filter
      when "created_by_me"
        @requests = @requests.created_by_user(current_user)
      end

      @requests = @requests.order(created_at: :desc)
    end

    # GET /asana-intake/requests/:id
    def show
      @generating = false
    end

    # GET /asana-intake/requests/new
    def new
      @request = current_project.intake_requests.build
    end

    # POST /asana-intake/requests
    def create
      @request = current_project.intake_requests.build(request_params)
      @request.created_by = current_user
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
            @request.intake_plans.create!(
              content: params[:plan_content],
              created_by: current_user
            )

            # Extract structured data from the plan
            extracted = PlanExtractor.new(params[:plan_content]).extract
            @request.update!(extracted)
          end

          # Do NOT auto-push to Asana — user reviews and sends manually
          respond_to do |format|
            format.html { redirect_to asana_intake_request_path(@request), notice: "Request shaped successfully. Review the plan and send to Asana when ready." }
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

    # POST /asana-intake/requests/:id/comment
    # Send a followup message to the planning agent to refine the plan
    def comment
      message = params[:message]

      if message.blank?
        respond_to do |format|
          format.turbo_stream { head :unprocessable_entity }
          format.html { redirect_to asana_intake_request_path(@request), alert: "Message cannot be blank." }
        end
        return
      end

      # Send followup to the planning agent
      @followup_sent = false
      if @request.planning_agent_id.present?
        begin
          client = CursorApi::Client.new
          # Guard against stale poll responses from the previous turn by
          # recording message count before sending this follow-up.
          conversation = client.get_conversation(@request.planning_agent_id)
          current_count = (conversation["messages"] || []).length
          session[followup_message_count_session_key] = current_count + 1

          agent = Agents::PlanRefinementAgent.new(@request)
          agent.followup(message)
          @followup_sent = true
        rescue StandardError => e
          Rails.logger.error "[Asana Intake] Failed to send followup to planning agent: #{e.message}"
        end
      end

      respond_to do |format|
        format.turbo_stream do
          streams = []
          if @followup_sent
            streams << turbo_stream.update(
              "asana_intake_plan_editor",
              partial: "asana_intake/requests/plan_editor",
              locals: { request: @request, generating: true }
            )
          end
          render turbo_stream: streams
        end
        format.html { redirect_to asana_intake_request_path(@request) }
      end
    end

    # GET /asana-intake/requests/:id/poll
    # Poll for planning agent status updates
    def poll
      @planning_agent_finished = false

      if @request.planning_agent_id.present?
        check_planning_agent_status
      end

      respond_to do |format|
        format.turbo_stream do
          streams = []
          if @planning_agent_finished
            streams << turbo_stream.update(
              "asana_intake_plan_editor",
              partial: "asana_intake/requests/plan_editor",
              locals: { request: @request.reload, generating: false }
            )
          end
          render turbo_stream: streams
        end
        format.html { redirect_to asana_intake_request_path(@request) }
      end
    end

    # PATCH /asana-intake/requests/:id/update_plan
    # Auto-save endpoint for plan content
    def update_plan
      plan_content = params[:plan_content]

      if plan_content.blank?
        head :unprocessable_entity
        return
      end

      plan = @request.latest_plan || @request.intake_plans.build(created_by: current_user)

      if plan.new_record?
        plan.content = plan_content
        plan.save!
      else
        plan.update!(content: plan_content)
      end

      # Re-extract structured data from the updated plan
      extracted = PlanExtractor.new(plan_content).extract
      @request.update!(extracted)

      render json: { success: true, saved_at: Time.current.iso8601 }
    rescue ActiveRecord::RecordInvalid => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    end

    # POST /asana-intake/requests/:id/send_to_asana
    # Push the shaped task to Asana on demand
    def send_to_asana
      project = @request.intake_project

      unless project.asana_configured?
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              "asana_status_area",
              html: '<div class="rounded-lg bg-amber-900/30 border border-amber-700/50 px-4 py-3 text-sm text-amber-300">Asana is not configured for this project. Please configure Asana settings first.</div>'.html_safe
            )
          end
          format.html { redirect_to asana_intake_request_path(@request), alert: "Asana is not configured for this project." }
        end
        return
      end

      unless project.asana_access_token.present?
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              "asana_status_area",
              html: '<div class="rounded-lg bg-amber-900/30 border border-amber-700/50 px-4 py-3 text-sm text-amber-300">
                <p class="font-medium">Missing Asana access token</p>
                <p class="mt-1 text-amber-400/80 text-xs">Set the ASANA_ACCESS_TOKEN environment variable. Get a token at https://app.asana.com/0/developer-console</p>
              </div>'.html_safe
            )
          end
          format.html { redirect_to asana_intake_request_path(@request), alert: "Missing ASANA_ACCESS_TOKEN environment variable." }
        end
        return
      end

      begin
        push_to_asana(@request, @request.latest_plan&.content)

        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              "asana_status_area",
              partial: "asana_intake/requests/asana_status",
              locals: { request: @request.reload }
            )
          end
          format.html { redirect_to asana_intake_request_path(@request), notice: "Task pushed to Asana successfully!" }
        end
      rescue StandardError => e
        Rails.logger.error "[Asana Intake] Failed to push to Asana: #{e.class} - #{e.message}"
        Rails.logger.error e.backtrace&.first(10)&.join("\n")

        error_detail = case e
        when ::Asana::Client::AuthenticationError
          "Asana authentication failed — your Personal Access Token may be expired or invalid. Generate a new one at https://app.asana.com/0/developer-console"
        when ::Asana::Client::NotFoundError
          "Asana project not found — the configured Project GID may be incorrect. Check Asana Settings."
        when ::Asana::Client::RateLimitError
          "Asana rate limit reached. Please wait a moment and try again."
        else
          "#{e.class}: #{e.message}"
        end

        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              "asana_status_area",
              html: %(<div class="rounded-lg bg-red-900/30 border border-red-700/50 px-4 py-3 text-sm text-red-300">
                <p class="font-medium">Failed to push to Asana</p>
                <p class="mt-1 text-red-400/80 text-xs">#{ERB::Util.html_escape(error_detail)}</p>
              </div>).html_safe
            )
          end
          format.html { redirect_to asana_intake_request_path(@request), alert: "Failed to push to Asana: #{error_detail}" }
        end
      end
    end

    private

    def set_request
      @request = IntakeRequest.find(params[:id])
    end

    def require_project
      unless current_project
        respond_to do |format|
          format.html { redirect_to asana_intake_root_path, alert: "No project found. Please select a project first." }
          format.json { render json: { success: false, errors: [ "No project found. Please select a project first." ] }, status: :unprocessable_entity }
        end
      end
    end

    def request_params
      params.require(:request).permit(:original_input)
    end

    def push_to_asana(request, plan_content)
      result = ::Asana::TaskCreator.new(
        project: request.intake_project,
        request: request,
        plan_content: plan_content || request.latest_plan&.content
      ).create_task

      request.update!(
        asana_task_gid: result[:gid],
        asana_task_url: result[:url]
      )

      Rails.logger.info "[Asana Intake] Pushed request #{request.id} to Asana: #{result[:url]}"
    end

    def check_planning_agent_status
      return unless @request.planning_agent_id

      client = CursorApi::Client.new
      agent_status = client.get_agent(@request.planning_agent_id)
      status_str = agent_status["status"]&.to_s&.upcase

      if status_str == "FINISHED"
        conv = client.get_conversation(@request.planning_agent_id)
        messages = conv["messages"] || []

        # Race condition guard: Cursor may briefly report the previous turn's
        # finished state before the new follow-up appears in conversation.
        followup_count = session[followup_message_count_session_key]
        if followup_count.present?
          return if messages.length <= followup_count
          session.delete(followup_message_count_session_key)
        end

        # If the last message is from the user (a followup we just sent),
        # the agent hasn't responded yet — keep polling
        last_message = messages.last
        return if last_message && last_message["type"] == "user_message"

        last_agent_msg = messages.reverse.find { |m| m["type"] == "assistant_message" }

        if last_agent_msg
          updated_plan = extract_plan_from_agent_response(last_agent_msg["text"])

          if updated_plan.present?
            plan = @request.latest_plan || @request.intake_plans.build(created_by: @request.created_by)
            plan.content = updated_plan
            plan.save!

            # Re-extract structured data from the updated plan
            extracted = PlanExtractor.new(updated_plan).extract
            @request.update!(extracted)

            Rails.logger.info "[Asana Intake] Updated plan for request #{@request.id} from planning agent"
          end
        end

        @planning_agent_finished = true
      end
    rescue CursorApi::Client::Error => e
      Rails.logger.error "[Asana Intake] Failed to check planning agent status: #{e.message}"
    rescue StandardError => e
      Rails.logger.error "[Asana Intake] Error processing planning agent response: #{e.message}"
    end

    def extract_plan_from_agent_response(content)
      return nil unless content.present?

      if (start = content.index("## Request Details"))
        return content[start..].gsub(/---\s*STATUS:\s*\w+\s*$/i, "").strip
      end

      if (match = content.match(/^(##\s+(?:Updated\s+)?Plan\b.*)/mi))
        return match[1].gsub(/---\s*STATUS:\s*\w+\s*$/i, "").strip
      end

      if content.match?(/^##\s+/m)
        return content.gsub(/---\s*STATUS:\s*\w+\s*$/i, "").strip
      end

      nil
    end

    def followup_message_count_session_key
      :"asana_intake_request_#{@request.id}_message_count_at_followup"
    end
  end
end
