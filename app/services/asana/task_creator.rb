# frozen_string_literal: true

module Asana
  # Maps a shaped task (from PlanExtractor output) to an Asana task.
  #
  # The task description uses html_notes for rich formatting, with automatic
  # fallback to plain text notes if Asana rejects the XML.
  #
  # Asana html_notes only supports a strict subset of tags (no <br>, no <h3>,
  # no <p>). Line breaks are \n characters. See:
  # https://developers.asana.com/docs/rich-text
  #
  # Custom fields (like LPL Status) are auto-detected and set.
  #
  # Usage:
  #   result = Asana::TaskCreator.new(
  #     project: project,
  #     request: request,
  #     plan_content: "## Implementation Plan\n..."
  #   ).create_task
  #
  #   result[:gid]  # => "1234567890"
  #   result[:url]  # => "https://app.asana.com/0/0/1234567890"
  #
  class TaskCreator
    # Custom field names we auto-detect (case-insensitive match)
    LPL_STATUS_FIELD = "LPL Status"
    LPL_STATUS_VALUE = "Shaping"

    def initialize(project:, request:, plan_content:)
      @project = project
      @request = request
      @plan_content = plan_content
    end

    # Create an Asana task from the shaped request.
    # Tries html_notes for rich formatting; falls back to plain text if rejected.
    # @return [Hash] { gid: String, url: String }
    def create_task
      client = Client.new(access_token: @project.asana_access_token)
      custom_fields = detect_custom_fields(client)

      task_data = begin
        client.create_task(
          project_gid: @project.asana_project_gid,
          name: task_name,
          html_notes: task_html_notes,
          custom_fields: custom_fields
        )
      rescue Client::Error => e
        raise unless e.message.include?("XML is invalid")

        Rails.logger.warn "[Asana] html_notes rejected, falling back to plain text: #{e.message}"
        client.create_task(
          project_gid: @project.asana_project_gid,
          name: task_name,
          notes: task_plain_notes,
          custom_fields: custom_fields
        )
      end

      {
        gid: task_data["gid"],
        url: task_data["permalink_url"] || "https://app.asana.com/0/0/#{task_data["gid"]}"
      }
    end

    private

    def task_name
      title = @request.generated_title.presence || @request.original_input.truncate(100)

      type_prefix = case @request.request_type
      when "new_feature" then "[New] "
      when "update" then "[Update] "
      when "fix" then "[Fix] "
      when "chore" then "[Chore] "
      else ""
      end

      "#{type_prefix}#{title}"
    end

    # ── Rich HTML notes ──────────────────────────────────────────────────
    #
    # Builds a full markdown document from the request fields, then converts
    # it to Asana-compatible XML via MarkdownToHtml (Redcarpet with a custom
    # renderer that only emits Asana-supported tags).
    def task_html_notes
      MarkdownToHtml.convert(task_markdown)
    end

    # Assemble the full task description as markdown. When plan content is
    # available, use it directly — the agent already produces a well-structured
    # document with all fields. Only fall back to extracted request fields when
    # no plan content exists.
    def task_markdown
      sections = []

      if @plan_content.present?
        sections << @plan_content
      else
        sections += markdown_from_extracted_fields
      end

      sections << ""
      sections << "---"
      sections << "## Original Request"
      sections << @request.original_input

      sections.join("\n")
    end

    # Build markdown sections from extracted request fields (fallback when
    # no plan content is available).
    def markdown_from_extracted_fields
      sections = []

      if @request.user_story_persona.present?
        sections << "## User Story"
        sections << "**As a** #{@request.user_story_persona}"
        sections << "**I want** #{@request.user_story_action}" if @request.user_story_action.present?
        sections << "**So that** #{@request.user_story_outcome}" if @request.user_story_outcome.present?
        sections << ""
      end

      if @request.summary.present?
        sections << "## Summary"
        sections << @request.summary
        sections << ""
      end

      metadata = []
      metadata << "**Type:** #{@request.request_type&.humanize}" if @request.request_type.present?
      metadata << "**Estimate:** #{@request.estimate_days} dev days" if @request.estimate_days.present?
      if @request.respond_to?(:request_number) && @request.request_number.present?
        metadata << "**Nova Request:** REQ-#{@request.request_number}"
      end

      if metadata.any?
        sections << "## Details"
        sections += metadata
        sections << ""
      end

      sections
    end

    # ── Plain text fallback ──────────────────────────────────────────────

    def task_plain_notes
      sections = []

      if @plan_content.present?
        sections << @plan_content
      else
        sections += plain_text_from_extracted_fields
      end

      sections << ""
      sections << "#{"─" * 40}"
      sections << "ORIGINAL REQUEST"
      sections << "#{"─" * 40}"
      sections << @request.original_input

      sections.join("\n")
    end

    # Build plain-text sections from extracted request fields (fallback when
    # no plan content is available).
    def plain_text_from_extracted_fields
      sections = []

      if @request.user_story_persona.present?
        sections << "USER STORY"
        sections << "As a #{@request.user_story_persona}"
        sections << "I want #{@request.user_story_action}" if @request.user_story_action.present?
        sections << "So that #{@request.user_story_outcome}" if @request.user_story_outcome.present?
        sections << ""
      end

      if @request.summary.present?
        sections << "SUMMARY"
        sections << @request.summary
        sections << ""
      end

      metadata = []
      metadata << "Type: #{@request.request_type&.humanize}" if @request.request_type.present?
      metadata << "Estimate: #{@request.estimate_days} dev days" if @request.estimate_days.present?
      if @request.respond_to?(:request_number) && @request.request_number.present?
        metadata << "Nova Request: REQ-#{@request.request_number}"
      end

      if metadata.any?
        sections << "DETAILS"
        sections += metadata
        sections << ""
      end

      sections
    end

    # Look up the project's custom fields and auto-map known fields.
    # Currently supports: "LPL Status" → "Shaping" (if the field exists on the project)
    def detect_custom_fields(client)
      fields = {}

      begin
        custom_field_settings = client.list_custom_fields(project_gid: @project.asana_project_gid)

        custom_field_settings.each do |setting|
          cf = setting["custom_field"]
          next unless cf

          # Match "LPL Status" (case-insensitive)
          if cf["name"]&.strip&.downcase == LPL_STATUS_FIELD.downcase && cf["type"] == "enum"
            # Find the "Shaping" enum option
            enum_options = cf["enum_options"] || []
            planning_option = enum_options.find { |opt| opt["name"]&.strip&.downcase == LPL_STATUS_VALUE.downcase }

            if planning_option
              fields[cf["gid"]] = planning_option["gid"]
              Rails.logger.info "[Asana] Setting #{LPL_STATUS_FIELD} = #{LPL_STATUS_VALUE} (field: #{cf["gid"]}, value: #{planning_option["gid"]})"
            end
          end
        end
      rescue Client::Error => e
        Rails.logger.warn "[Asana] Could not detect custom fields: #{e.message}"
      end

      fields
    end
  end
end
