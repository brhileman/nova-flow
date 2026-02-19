# frozen_string_literal: true

class IntakeController < ApplicationController
  before_action :require_project

  # POST /intake/start
  # Creates ephemeral agent, stores agent_id in session, returns JSON with agent_id
  def start
    original_input = params[:original_input]

    if original_input.blank?
      render json: { success: false, error: "Please describe your request." }, status: :unprocessable_entity
      return
    end

    images = parse_intake_images(params[:images])

    begin
      agent = Agents::EphemeralIntakeAgent.new(
        project: current_project,
        original_input: original_input,
        model: params[:model].presence,
        images: images
      )
      agent.launch

      # Store in session for subsequent requests
      session[:intake_agent_id] = agent.agent_id
      session[:intake_original_input] = original_input
      session[:intake_model] = params[:model].presence

      render json: {
        success: true,
        agent_id: agent.agent_id
      }
    rescue Agents::EphemeralIntakeAgent::ProjectNotConfiguredError => e
      render json: { success: false, error: e.message }, status: :unprocessable_entity
    rescue StandardError => e
      Rails.logger.error "[Intake] Failed to launch agent: #{e.message}"
      render json: { success: false, error: "Failed to start intake process. Please try again." }, status: :internal_server_error
    end
  end

  # POST /intake/message
  # Sends message to ephemeral agent
  def message
    agent_id = session[:intake_agent_id]
    message_text = params[:message]

    unless agent_id
      render json: { success: false, error: "No active intake session." }, status: :unprocessable_entity
      return
    end

    if message_text.blank?
      render json: { success: false, error: "Message cannot be empty." }, status: :unprocessable_entity
      return
    end

    begin
      client = CursorApi::Client.new

      # Race condition guard (same pattern as technical_guidances_controller):
      # Record the current message count BEFORE sending the follow-up.
      # After followup(), the agent status may still be FINISHED from the
      # previous turn, and the conversation may not yet include our new message.
      # Polling must wait until the conversation grows past this count.
      conversation = client.get_conversation(agent_id)
      current_count = (conversation["messages"] || []).length
      session[:intake_message_count_at_followup] = current_count + 1

      client.followup(agent_id, prompt: message_text)

      render json: { success: true }
    rescue CursorApi::Client::Error => e
      Rails.logger.error "[Intake] Failed to send message: #{e.message}"
      render json: { success: false, error: "Failed to send message." }, status: :internal_server_error
    end
  end

  # GET /intake/poll
  # Checks agent status, returns status and conversation
  def poll
    agent_id = session[:intake_agent_id]

    unless agent_id
      render json: { success: false, error: "No active intake session." }, status: :unprocessable_entity
      return
    end

    begin
      client = CursorApi::Client.new
      agent_status = client.get_agent(agent_id)
      conversation = client.get_conversation(agent_id)

      status_str = agent_status["status"]&.to_s&.upcase
      messages = conversation["messages"] || []

      # Determine the intake status based on agent status and content
      intake_status = determine_intake_status(status_str, messages)

      # Race condition guard: after a followup, the conversation API may still
      # return stale data from the previous turn. Don't accept a terminal status
      # until the conversation has grown past the count we recorded at followup time.
      if session[:intake_message_count_at_followup]
        if messages.length <= session[:intake_message_count_at_followup]
          intake_status = "processing"
        else
          session.delete(:intake_message_count_at_followup)
        end
      end

      response = {
        success: true,
        status: intake_status,
        messages: format_messages(messages),
        original_input: session[:intake_original_input]
      }

      # If plan is ready, include the plan content
      if intake_status == "plan_ready"
        plan_content = extract_plan_content(messages)
        response[:plan_content] = plan_content
      end

      render json: response
    rescue CursorApi::Client::Error => e
      Rails.logger.error "[Intake] Failed to poll agent: #{e.message}"
      render json: { success: false, error: "Failed to check status." }, status: :internal_server_error
    end
  end

  private

  def require_project
    unless current_project
      render json: { success: false, error: "No project selected." }, status: :unprocessable_entity
    end
  end

  # Parse and validate images from the client (pass-through, no storage needed).
  # Expects an array of { data: "base64...", dimension: { width:, height: } }.
  def parse_intake_images(raw_images)
    return [] if raw_images.blank?

    raw_images.first(5).filter_map do |img|
      next unless img.is_a?(ActionController::Parameters) || img.is_a?(Hash)
      next unless img[:data].present?

      entry = { data: img[:data].to_s }
      if img[:dimension].present?
        entry[:dimension] = {
          width: img[:dimension][:width].to_i,
          height: img[:dimension][:height].to_i
        }
      end
      entry
    end
  end

  def determine_intake_status(agent_status, messages)
    return "processing" unless agent_status == "FINISHED"

    # Race condition guard: after a followup() call, the agent status may still
    # be "FINISHED" from the previous turn before the new processing starts.
    # If the last message is a user_message, the agent hasn't responded yet.
    last_message = messages.last
    if last_message && last_message["type"] == "user_message"
      return "processing"
    end

    # Check the last assistant message for status markers
    last_assistant_msg = messages.reverse.find { |m| m["type"] == "assistant_message" }
    return "processing" unless last_assistant_msg

    content = last_assistant_msg["text"] || ""

    # Check for plan markers FIRST (agent outputs "STATUS: clarified" when plan is ready)
    # This must come before clarification check to avoid false positives from conversation history
    if content.match?(/STATUS:\s*clarified/i) ||
       content.include?("## Request Details") ||
       content.include?("## Plan") ||
       content.include?("### Tasks") ||
       content.include?("## Summary")
      return "plan_ready"
    end

    # Check for clarification markers (agent outputs "STATUS: needs_clarification")
    if content.match?(/STATUS:\s*needs_clarification/i) ||
       content.include?("could you clarify") ||
       content.include?("I need more information") ||
       content.include?("Can you tell me more")
      return "needs_clarification"
    end

    # Default to needs_clarification if finished but unclear
    "needs_clarification"
  end

  def extract_plan_content(messages)
    last_assistant_msg = messages.reverse.find { |m| m["type"] == "assistant_message" }
    return nil unless last_assistant_msg

    content = last_assistant_msg["text"] || ""

    # Strip any preamble text before the plan heading
    # (e.g., "Thank you for the clarification! I now have a complete understanding...")
    plan_start = content.index("## Request Details")
    content = content[plan_start..] if plan_start

    # Remove status markers and return the plan content
    content
      .gsub(/---\s*STATUS:\s*clarified\s*$/i, "")
      .gsub(/STATUS:\s*clarified/i, "")
      .strip
  end

  def format_messages(messages)
    messages.map do |msg|
      is_user = msg["type"] == "user_message"
      raw_text = msg["text"] || ""
      # For user messages, extract just the user's actual input (hide system prompts)
      display_text = is_user ? helpers.display_message_text(raw_text) : raw_text

      {
        type: msg["type"],
        text: display_text,
        timestamp: msg["timestamp"]
      }
    end
  end
end
