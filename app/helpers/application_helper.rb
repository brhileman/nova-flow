# frozen_string_literal: true

module ApplicationHelper
  # Breadcrumb helpers for hierarchical navigation

  # Breadcrumb for project page: Home > Project Name
  def breadcrumb_for_project(project)
    [
      { label: "Home", path: root_path },
      { label: project.name, path: nil }
    ]
  end

  # Breadcrumb for request page: Home > Project Name > REQ-123
  def breadcrumb_for_request(request)
    [
      { label: "Home", path: root_path },
      { label: request.project.name, path: project_path(request.project) },
      { label: "REQ-#{request.request_number}", path: nil }
    ]
  end

  # Sanitize a user-supplied URL to prevent javascript: XSS.
  # Returns nil for non-HTTP(S) URLs so link_to won't render a dangerous href.
  def safe_external_url(url)
    return nil if url.blank?

    uri = URI.parse(url)
    uri.scheme&.match?(/\Ahttps?\z/i) ? url : nil
  rescue URI::InvalidURIError
    nil
  end

  # Returns a human-readable display name for a stored model ID.
  # Blank/nil → "Auto"; otherwise looks up the cached model list or humanizes the ID.
  def model_display_name(model_id)
    return "Auto" if model_id.blank?

    cached = CursorApi::ModelsCache.available_models.find { |m| m["id"] == model_id }
    cached ? cached["name"] : CursorApi::ModelsCache.humanize_model_id(model_id)
  end
end
