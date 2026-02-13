# frozen_string_literal: true

class TechnicalGuidance < ApplicationRecord
  belongs_to :request
  belongs_to :user, optional: true

  validates :request, uniqueness: true

  # Status values
  STATUSES = %w[empty generating needs_clarification ready].freeze

  # Status helpers
  def empty_status?
    status == "empty"
  end

  def generating?
    status == "generating"
  end

  def needs_clarification?
    status == "needs_clarification"
  end

  def ready?
    status == "ready"
  end

  # Check if a plan has been provided (used by ExecutionAgent)
  def provided?
    plan_content.present?
  end

  # Display name: prefer user name, fall back to "Unknown"
  def display_provider_name
    user&.name || "Unknown"
  end
end
