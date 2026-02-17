# frozen_string_literal: true

# Shared sorting and filtering logic for request lists.
# Used by ProjectsController#show and RequestsController#index.
module RequestFiltering
  extend ActiveSupport::Concern

  ALLOWED_SORT_COLUMNS = %w[request_number request_type created_at status priority assignee].freeze
  DEFAULT_SORT = "created_at"
  DEFAULT_DIRECTION = "desc"

  # Maps user-facing stage filter values to the underlying status column values
  STAGE_STATUS_MAP = {
    "planning"  => %w[plan_ready],
    "coding"    => %w[execution_in_progress],
    "review"    => %w[in_review changes_requested],
    "merged"    => %w[merged],
    "closed"    => %w[closed]
  }.freeze

  private

  # Apply sorting and filtering to a requests scope.
  # Sets @sort_column, @sort_direction, @type_filters, @stage_filters for use in views.
  def apply_request_sorting_and_filtering(requests)
    @sort_column      = sort_column
    @sort_direction   = sort_direction
    @type_filters     = Array(params[:type_filter]).select(&:present?)
    @stage_filters    = Array(params[:stage_filter]).select(&:present?)
    @priority_filters = Array(params[:priority_filter]).select(&:present?)

    # Apply type filter (multi-select)
    if @type_filters.any?
      requests = requests.where(request_type: @type_filters.map { |t| Request.request_types[t] }.compact)
    end

    # Apply stage filter (multi-select, maps to status values)
    if @stage_filters.any?
      statuses = @stage_filters.flat_map { |stage| STAGE_STATUS_MAP[stage] }.compact
      requests = requests.where(status: statuses) if statuses.any?
    end

    # Apply priority filter (multi-select)
    if @priority_filters.any?
      requests = requests.where(priority: @priority_filters.map { |p| Request.priorities[p] }.compact)
    end

    # Apply sorting
    requests = apply_sort(requests, @sort_column, @sort_direction)

    requests
  end

  def sort_column
    col = params[:sort]
    ALLOWED_SORT_COLUMNS.include?(col) ? col : DEFAULT_SORT
  end

  def sort_direction
    %w[asc desc].include?(params[:direction]) ? params[:direction] : DEFAULT_DIRECTION
  end

  def apply_sort(requests, column, direction)
    if column == "status"
      # Sort by logical phase order rather than alphabetical status string
      phase_order = Arel.sql(<<~SQL.squish)
        CASE status
          WHEN 'plan_ready' THEN 1
          WHEN 'execution_in_progress' THEN 2
          WHEN 'in_review' THEN 3
          WHEN 'changes_requested' THEN 4
          WHEN 'merged' THEN 5
          WHEN 'closed' THEN 6
          ELSE 7
        END #{direction == 'desc' ? 'DESC' : 'ASC'}
      SQL
      requests.order(phase_order)
    elsif column == "priority"
      # priority is an integer enum (high:0, medium:1, low:2); NULLs always last
      dir = direction == "desc" ? "DESC" : "ASC"
      requests.order(Arel.sql("priority #{dir} NULLS LAST"))
    elsif column == "assignee"
      # Sort by assignee name via left join; unassigned (NULL) always last
      dir = direction == "desc" ? "DESC" : "ASC"
      nulls = direction == "desc" ? "LAST" : "LAST"
      requests
        .left_joins(:assignee)
        .order(Arel.sql("users.name #{dir} NULLS #{nulls}"))
    else
      requests.order(column => direction)
    end
  end
end
