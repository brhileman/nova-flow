# frozen_string_literal: true

module Asana
  # Maps a shaped task (from PlanExtractor output) to an Asana task.
  #
  # The task name comes from the extracted title.
  # The task description is sent as html_notes for rich formatting in Asana.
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

    # Create an Asana task from the shaped request
    # @return [Hash] { gid: String, url: String }
    def create_task
      client = Client.new(access_token: @project.asana_access_token)

      # Auto-detect and set custom fields (e.g. LPL Status)
      custom_fields = detect_custom_fields(client)

      task_data = client.create_task(
        project_gid: @project.asana_project_gid,
        name: task_name,
        html_notes: task_html_notes,
        custom_fields: custom_fields
      )

      {
        gid: task_data["gid"],
        url: task_data["permalink_url"] || "https://app.asana.com/0/0/#{task_data["gid"]}"
      }
    end

    private

    # Build the task name from the extracted title or original input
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

    # Build Asana-compatible HTML notes for rich formatting.
    # Asana html_notes supports: body, h1-h3, strong, em, u, s, ul, ol, li, a, br, hr, code
    def task_html_notes
      sections = []

      # User story section
      if @request.user_story_persona.present?
        sections << "<h2>User Story</h2>"
        sections << "<strong>As a</strong> #{esc @request.user_story_persona}<br>"
        sections << "<strong>I want</strong> #{esc @request.user_story_action}<br>" if @request.user_story_action.present?
        sections << "<strong>So that</strong> #{esc @request.user_story_outcome}" if @request.user_story_outcome.present?
        sections << "<br>"
      end

      # Summary for fix/chore requests
      if @request.summary.present?
        sections << "<h2>Summary</h2>"
        sections << "#{esc @request.summary}"
        sections << "<br>"
      end

      # Metadata
      metadata = []
      metadata << "<strong>Type:</strong> #{esc @request.request_type&.humanize}" if @request.request_type.present?
      metadata << "<strong>Estimate:</strong> #{esc @request.estimate_days.to_s} dev days" if @request.estimate_days.present?
      metadata << "<strong>Nova Request:</strong> REQ-#{@request.request_number}" if @request.request_number.present?

      if metadata.any?
        sections << "<h2>Metadata</h2>"
        sections << metadata.join("<br>")
        sections << "<br>"
      end

      # Full shaped plan (convert markdown to Asana HTML)
      if @plan_content.present?
        sections << "<hr>"
        sections << "<h1>Shaped Task Details</h1>"
        sections << markdown_to_asana_html(@plan_content)
      end

      # Original request
      sections << "<hr>"
      sections << "<h2>Original Request</h2>"
      sections << esc(@request.original_input)

      "<body>#{sections.join("\n")}</body>"
    end

    # Convert markdown to Asana-compatible HTML subset.
    # Handles: headers, bold, italic, lists, horizontal rules, code, line breaks.
    # Strips unsupported elements (images, tables, etc.)
    def markdown_to_asana_html(text)
      return "" if text.blank?

      lines = text.lines.map(&:rstrip)
      html_parts = []
      in_list = false
      list_type = nil

      lines.each do |line|
        # Horizontal rule
        if line.match?(/\A\s*---+\s*\z/) || line.match?(/\A\s*\*\*\*+\s*\z/)
          html_parts << close_list(in_list, list_type)
          in_list = false
          html_parts << "<hr>"
          next
        end

        # Headers
        if (m = line.match(/\A(#{1,3})\s+(.+)/))
          html_parts << close_list(in_list, list_type)
          in_list = false
          level = m[1].length
          html_parts << "<h#{level}>#{inline_format(m[2])}</h#{level}>"
          next
        end

        # Unordered list items (- or *)
        if (m = line.match(/\A\s*[-*]\s+(.+)/))
          unless in_list && list_type == :ul
            html_parts << close_list(in_list, list_type)
            html_parts << "<ul>"
            in_list = true
            list_type = :ul
          end
          html_parts << "<li>#{inline_format(m[1])}</li>"
          next
        end

        # Ordered list items
        if (m = line.match(/\A\s*\d+\.\s+(.+)/))
          unless in_list && list_type == :ol
            html_parts << close_list(in_list, list_type)
            html_parts << "<ol>"
            in_list = true
            list_type = :ol
          end
          html_parts << "<li>#{inline_format(m[1])}</li>"
          next
        end

        # Close any open list
        if in_list
          html_parts << close_list(in_list, list_type)
          in_list = false
          list_type = nil
        end

        # Empty lines become line breaks
        if line.strip.empty?
          html_parts << "<br>"
          next
        end

        # Regular text with inline formatting
        html_parts << "#{inline_format(line)}<br>"
      end

      # Close any remaining open list
      html_parts << close_list(in_list, list_type) if in_list

      html_parts.compact.join("\n")
    end

    # Apply inline markdown formatting (bold, italic, code, links)
    def inline_format(text)
      result = esc(text)
      # Bold: **text** or __text__
      result = result.gsub(/\*\*(.+?)\*\*/, '<strong>\1</strong>')
      result = result.gsub(/__(.+?)__/, '<strong>\1</strong>')
      # Italic: *text* or _text_ (but not inside words)
      result = result.gsub(/(?<!\w)\*([^*]+?)\*(?!\w)/, '<em>\1</em>')
      result = result.gsub(/(?<!\w)_([^_]+?)_(?!\w)/, '<em>\1</em>')
      # Inline code: `text`
      result = result.gsub(/`([^`]+?)`/, '<code>\1</code>')
      # Links: [text](url)
      result = result.gsub(/\[([^\]]+?)\]\(([^)]+?)\)/, '<a href="\2">\1</a>')
      result
    end

    def close_list(in_list, list_type)
      return nil unless in_list
      list_type == :ol ? "</ol>" : "</ul>"
    end

    # HTML-escape text for safe insertion
    def esc(text)
      return "" if text.nil?
      ERB::Util.html_escape(text)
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
