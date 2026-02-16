# frozen_string_literal: true

class TechnicalGuidancesController < ApplicationController
  before_action :set_request
  before_action :set_or_build_technical_guidance, only: [ :followup, :poll, :update_plan ]

  # POST /requests/:request_id/technical_guidance/generate
  # Creates the TechnicalGuidance record and launches the TechnicalPlanningAgent
  def generate
    prompt = params[:original_prompt].presence

    @technical_guidance = @request.technical_guidance || @request.build_technical_guidance
    @technical_guidance.assign_attributes(
      user: current_user,
      original_prompt: prompt,
      status: "generating"
    )

    if @technical_guidance.save
      begin
        agent = Agents::TechnicalPlanningAgent.new(@technical_guidance)
        agent.launch(model: params[:model].presence)
        @technical_guidance.update_column(:agent_model, params[:model].presence)

        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: turbo_stream.update(
              "technical_plan_panel",
              partial: "requests/technical_guidance_form",
              locals: { request: @request.reload }
            )
          end
          format.html { redirect_to request_path(@request, panel: "technical") }
        end
      rescue Agents::TechnicalPlanningAgent::ProjectNotConfiguredError => e
        @technical_guidance.update!(status: "empty")
        respond_to do |format|
          format.turbo_stream { head :unprocessable_entity }
          format.html { redirect_to request_path(@request, panel: "technical"), alert: e.message }
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { redirect_to request_path(@request, panel: "technical"), alert: @technical_guidance.errors.full_messages.join(", ") }
      end
    end
  end

  # POST /requests/:request_id/technical_guidance/followup
  # Sends a follow-up message to the planning agent
  def followup
    message = params[:message]

    if message.blank?
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { redirect_to request_path(@request, panel: "technical"), alert: "Please provide a message." }
      end
      return
    end

    begin
      agent = Agents::TechnicalPlanningAgent.new(@technical_guidance)

      # Record message count before followup to detect new responses
      conv = agent.conversation
      current_count = (conv["messages"] || []).length
      @technical_guidance.update_column(:agent_message_count_at_followup, current_count + 1)

      agent.followup(message)

      # Set status back to generating since agent is working
      @technical_guidance.update!(status: "generating")

      @conversation = fetch_conversation

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "technical_plan_panel",
            partial: "requests/technical_guidance_form",
            locals: { request: @request.reload }
          )
        end
        format.html { redirect_to request_path(@request, panel: "technical") }
      end
    rescue StandardError => e
      Rails.logger.error "[TechnicalPlan] Failed to send followup: #{e.message}"
      @technical_guidance.update!(status: "ready") if @technical_guidance.generating?
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { redirect_to request_path(@request, panel: "technical"), alert: e.message }
      end
    end
  end

  # GET /requests/:request_id/technical_guidance/poll
  # Polls for agent status updates
  def poll
    begin
      if @technical_guidance.agent_id && @technical_guidance.generating?
        check_agent_status
      end
    rescue => e
      Rails.logger.error "[TechnicalPlan #{@technical_guidance.id}] Error in check_agent_status: #{e.message}"
    end

    @technical_guidance.reload

    respond_to do |format|
      format.turbo_stream do
        # Only re-render the panel when status has changed (ready/needs_clarification).
        # While still generating, return empty response so the loading animation
        # isn't disrupted by constant DOM replacement.
        if @technical_guidance.generating?
          head :ok
        else
          render turbo_stream: turbo_stream.update(
            "technical_plan_panel",
            partial: "requests/technical_guidance_form",
            locals: { request: @request.reload }
          )
        end
      end
      format.html { redirect_to request_path(@request, panel: "technical") }
    end
  end

  # PATCH /requests/:request_id/technical_guidance/update_plan
  # Auto-save endpoint for plan content edits
  def update_plan
    plan_content = params[:plan_content]

    if plan_content.blank?
      head :unprocessable_entity
      return
    end

    @technical_guidance.update!(plan_content: plan_content)
    render json: { success: true, saved_at: Time.current.iso8601 }
  rescue ActiveRecord::RecordInvalid => e
    render json: { success: false, error: e.message }, status: :unprocessable_entity
  end

  private

  def set_request
    @request = Request.find(params[:request_id])
  end

  def set_or_build_technical_guidance
    @technical_guidance = @request.technical_guidance
    unless @technical_guidance
      head :not_found
      nil
    end
  end

  def fetch_conversation
    return [] unless @technical_guidance&.agent_id

    begin
      client = CursorApi::Client.new
      conv = client.get_conversation(@technical_guidance.agent_id)
      conv["messages"] || []
    rescue CursorApi::Client::Error
      []
    end
  end

  def check_agent_status
    return unless @technical_guidance.agent_id

    begin
      client = CursorApi::Client.new

      # Guard: if we have a message count from a recent followup, verify the
      # conversation has actually grown before processing
      if @technical_guidance.agent_message_count_at_followup.present?
        conv = client.get_conversation(@technical_guidance.agent_id)
        current_count = (conv["messages"] || []).length

        if current_count <= @technical_guidance.agent_message_count_at_followup
          Rails.logger.info "[TechnicalPlan #{@technical_guidance.id}] Waiting for new message " \
                            "(#{current_count}/#{@technical_guidance.agent_message_count_at_followup})"
          return
        end

        agent_status = client.get_agent(@technical_guidance.agent_id)
        status_str = agent_status["status"]&.to_s&.upcase

        if status_str == "FINISHED"
          handle_agent_finished_with_conversation(conv)
        end
      else
        agent_status = client.get_agent(@technical_guidance.agent_id)
        status_str = agent_status["status"]&.to_s&.upcase

        Rails.logger.info "[TechnicalPlan #{@technical_guidance.id}] Agent status: #{status_str}"

        if status_str == "FINISHED"
          handle_agent_finished(client)
        end
      end
    rescue CursorApi::Client::Error => e
      Rails.logger.error "[TechnicalPlan #{@technical_guidance.id}] Error checking agent status: #{e.message}"
    end
  end

  def handle_agent_finished(client)
    conv = client.get_conversation(@technical_guidance.agent_id)
    handle_agent_finished_with_conversation(conv)
  end

  def handle_agent_finished_with_conversation(conv)
    last_agent_msg = (conv["messages"] || []).reverse.find { |m| m["type"] == "assistant_message" }

    unless last_agent_msg
      Rails.logger.warn "[TechnicalPlan #{@technical_guidance.id}] No assistant message found"
      @technical_guidance.update!(status: "needs_clarification")
      return
    end

    content = last_agent_msg["text"]
    detected_status = detect_status(content)

    Rails.logger.info "[TechnicalPlan #{@technical_guidance.id}] Detected status: #{detected_status}"

    case detected_status
    when :needs_clarification
      @technical_guidance.update!(status: "needs_clarification")
    when :ready
      plan_content = extract_plan_section(content) || content
      @technical_guidance.update!(
        status: "ready",
        plan_content: plan_content
      )
    else
      # Fallback: check if plan section exists
      plan_section = extract_plan_section(content)
      if plan_section.present?
        @technical_guidance.update!(status: "ready", plan_content: plan_section)
      else
        @technical_guidance.update!(status: "needs_clarification")
      end
    end
  end

  # Detect status from agent response
  def detect_status(content)
    return :unknown unless content

    if content.match?(/STATUS:\s*needs_clarification/i)
      :needs_clarification
    elsif content.match?(/STATUS:\s*ready/i)
      :ready
    else
      :unknown
    end
  end

  # Extract the technical plan section from agent response
  def extract_plan_section(content)
    return nil unless content

    # Try to find the "## Technical Plan" section
    match = content.match(/^##\s+Technical Plan\s*\n(.*?)(?=\n---\s*\nSTATUS:|\z)/mi)
    return "## Technical Plan\n#{match[1].strip}" if match

    # Fallback: try "## Plan" section
    match = content.match(/^##\s+Plan\s*\n(.*?)(?=\n---\s*\nSTATUS:|\z)/mi)
    return "## Plan\n#{match[1].strip}" if match

    nil
  end
end
