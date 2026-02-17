# frozen_string_literal: true

module RequestsHelper
  # Generates a sort link for a table column header.
  # Toggles direction when clicking the currently active sort column.
  # Preserves existing filter params (type_filter, stage_filter, filter).
  def sort_link(column, label, sort_column, sort_direction)
    is_active = (sort_column == column)
    new_direction = is_active && sort_direction == "asc" ? "desc" : "asc"
    # Default to desc on first click for date column, asc for others
    new_direction = "desc" if !is_active && column == "created_at"

    link_params = request.query_parameters.except("sort", "direction").merge(
      sort: column,
      direction: new_direction
    )

    link_to url_for(link_params), class: "group inline-flex items-center gap-1", data: { turbo_frame: "requests_table" } do
      concat content_tag(:span, label)
      concat sort_indicator(column, sort_column, sort_direction)
    end
  end

  # Renders an up/down arrow indicator for the active sort column.
  def sort_indicator(column, sort_column, sort_direction)
    if sort_column == column
      if sort_direction == "asc"
        # Up arrow
        content_tag(:svg, class: "h-3.5 w-3.5 text-cyan-400", fill: "none", viewBox: "0 0 24 24", stroke: "currentColor") do
          content_tag(:path, nil, "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": "2", d: "M5 15l7-7 7 7")
        end
      else
        # Down arrow
        content_tag(:svg, class: "h-3.5 w-3.5 text-cyan-400", fill: "none", viewBox: "0 0 24 24", stroke: "currentColor") do
          content_tag(:path, nil, "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": "2", d: "M19 9l-7 7-7-7")
        end
      end
    else
      # Neutral indicator (up/down combined, shown on hover)
      content_tag(:svg, class: "h-3.5 w-3.5 text-slate-600 group-hover:text-slate-400 transition-colors", fill: "none", viewBox: "0 0 24 24", stroke: "currentColor") do
        content_tag(:path, nil, "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-width": "2", d: "M7 16V4m0 0L3 8m4-4l4 4m6 0v12m0 0l4-4m-4 4l-4-4")
      end
    end
  end
end
