# frozen_string_literal: true

class RequestGroup < ApplicationRecord
  belongs_to :project
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :decomposition_plan, optional: true

  has_many :requests, dependent: :nullify

  validates :name, presence: true
  validates :name, uniqueness: { scope: :project_id, message: "already exists in this project" }

  scope :for_project, ->(project) { where(project: project) }
  scope :with_requests, -> { joins(:requests).distinct }
  scope :ordered, -> { order(Arel.sql("position IS NULL, position ASC, created_at ASC")) }

  before_create :assign_position

  private

  def assign_position
    return if position.present?

    max_position = project.request_groups.maximum(:position) || 0
    self.position = max_position + 1
  end
end
