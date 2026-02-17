# frozen_string_literal: true

class IntakeRequest < ApplicationRecord
  belongs_to :intake_project
  belongs_to :created_by, class_name: "User", optional: true
  has_many :intake_plans, dependent: :destroy

  enum :request_type, { new_feature: 0, update: 1, fix: 2, chore: 3 }, prefix: true
  enum :priority, { high: 0, medium: 1, low: 2 }, prefix: true

  validates :original_input, presence: true

  scope :created_by_user, ->(user) { where(created_by: user) }

  # Duck-type alias so agent services (BaseAgent, PlanRefinementAgent, etc.)
  # can call request.project and get the IntakeProject back
  def project
    intake_project
  end

  def display_title
    generated_title.presence || original_input.truncate(60)
  end

  def latest_plan
    intake_plans.order(version: :desc).first
  end

  def pushed_to_asana?
    asana_task_gid.present?
  end

  def asana_url
    asana_task_url.presence || (asana_task_gid.present? ? "https://app.asana.com/0/0/#{asana_task_gid}" : nil)
  end
end
