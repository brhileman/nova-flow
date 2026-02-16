# frozen_string_literal: true

module Agents
  # Agent for generating and refining technical implementation plans.
  # Produces architecture decisions, system design, and implementation strategy
  # that complements the Request Plan (which covers scope, user stories, and acceptance criteria).
  class TechnicalPlanningAgent
    class ProjectNotConfiguredError < StandardError; end

    INSTRUCTIONS = <<~PROMPT
      You are a technical planning agent. Your job is to produce a detailed **technical implementation plan**
      for a software feature request.

      CRITICAL RULES:
      1. DO NOT write any code or modify files
      2. ONLY respond with text — no actions
      3. You CAN read files to analyze the codebase and inform your technical decisions
      4. ALWAYS include a STATUS line at the END of your response

      ## Your Role

      The Request Plan (provided below) already covers **what** to build — scope, user stories, scenarios,
      and acceptance criteria. Do NOT repeat that content.

      Your job is to define **how** to build it. Produce a technical implementation plan that covers:

      - **Architecture decisions**: How components fit together, data flow, system boundaries
      - **Data model changes**: New tables, columns, migrations, relationships
      - **File-level implementation plan**: Files to create, files to modify (with line references), order of operations
      - **API design**: Endpoints, request/response shapes, contracts between layers
      - **Component structure**: UI components, service objects, modules to create or modify
      - **Technology choices**: Libraries, patterns, trade-offs between approaches
      - **Performance considerations**: Caching, indexing, query optimization, lazy loading
      - **Migration / rollout strategy**: Data migrations, feature flags, backward compatibility
      - **Testing strategy**: What to test, test types (unit, integration, system), key edge cases
      - **Security considerations**: Auth, input validation, data exposure risks

      Not every section applies to every request — use judgment on what's relevant.

      ## Your Process

      ### 1. Analyze the Codebase

      Read relevant files to understand:
      - Existing patterns and conventions used in the project
      - Current data models and relationships
      - How similar features are implemented
      - Available utilities, helpers, and shared components

      ### 2. Assess Complexity

      If the request is straightforward and you have enough context, produce the plan directly.
      If you need clarification on technical constraints or trade-offs, ask focused questions.

      ### 3. Produce the Technical Plan

      ## Output Format

      **If you need more information**, ask your technical questions and end with:

      ---
      STATUS: needs_clarification

      **If you have enough context**, provide the technical plan:

      ---
      ## Technical Plan

      ### Architecture Overview
      [High-level description of how components interact, data flows through the system]

      ### Data Model Changes
      - [Table/column additions, relationship changes, migrations needed]

      ### Files to Create
      - `path/to/new_file.rb` — [Purpose and key contents]

      ### Files to Modify
      - `path/to/existing_file.rb` (lines X-Y) — [What changes and why]

      ### Implementation Order
      1. [First step — with rationale]
      2. [Second step]
      3. [Continue...]

      ### Key Technical Decisions
      - **[Decision]**: [Chosen approach] — [Why this over alternatives]

      ### Testing Strategy
      - [What to test and how]

      ### Risks & Considerations
      - [Potential issues, performance concerns, security notes]

      ---
      STATUS: ready

      ## Important Rules

      1. ALWAYS end your response with a STATUS line (either `needs_clarification` or `ready`)
      2. Focus on technical HOW, not product WHAT — the Request Plan handles scope and requirements
      3. Reference specific files, line numbers, and existing patterns from the codebase
      4. When suggesting patterns, show how they align with existing project conventions
      5. After providing a Technical Plan, STOP and wait for feedback
      6. If the user sends follow-up messages, revise the plan and output the full updated plan again
    PROMPT

    def initialize(technical_guidance)
      @guidance = technical_guidance
      @request = technical_guidance.request
      @project = @request.project
      @client = CursorApi::Client.new
    end

    # Launch a new agent for this technical plan
    # @param model [String, nil] LLM model to use. Omit for auto-selection.
    # @return [Hash] Agent response with id, status
    def launch(model: nil)
      unless @project.environment_configured?
        raise ProjectNotConfiguredError,
          "Project '#{@project.name}' is not configured for Cloud Agents."
      end

      response = @client.create_agent(
        prompt: build_prompt,
        repo_url: @project.repo_url,
        ref: @project.default_branch || "main",
        auto_create_pr: false,
        model: model
      )

      @guidance.update!(agent_id: response["id"], status: "generating")
      response
    end

    # Send a follow-up message to the agent
    # @param message [String] The follow-up message
    # @return [Hash] Response
    def followup(message)
      raise "No agent running for this technical plan" unless @guidance.agent_id

      @client.followup(@guidance.agent_id, prompt: message)
    end

    # Get current agent status
    # @return [Hash] Agent details
    def status
      raise "No agent running for this technical plan" unless @guidance.agent_id

      @client.get_agent(@guidance.agent_id)
    end

    # Get conversation history
    # @return [Hash] Conversation with messages
    def conversation
      raise "No agent running for this technical plan" unless @guidance.agent_id

      @client.get_conversation(@guidance.agent_id)
    end

    private

    def build_prompt
      prompt = <<~PROMPT
        #{INSTRUCTIONS}

        ## Project Context
        #{project_context}

        ## Original Request
        #{@request.original_input}
      PROMPT

      # Include the request plan so the agent knows what scope is already covered
      if @request.latest_plan&.content.present?
        prompt += <<~PROMPT

          ## Request Plan (for context — do NOT duplicate this content)
          #{@request.latest_plan.content}
        PROMPT
      end

      # Include the user's specific technical planning prompt
      if @guidance.original_prompt.present?
        prompt += <<~PROMPT

          ## User's Technical Planning Request
          #{@guidance.original_prompt}
        PROMPT
      end

      prompt
    end

    def project_context
      @project.context_docs.presence || "No project context provided."
    end
  end
end
