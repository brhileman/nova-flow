# frozen_string_literal: true

class Project < ApplicationRecord
  has_many :requests, dependent: :destroy
  has_many :request_groups, dependent: :destroy
  has_many :decomposition_plans, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user

  enum :tool, { nova_flow: 0, asana_intake: 1 }, prefix: true

  validates :name, presence: true
  validates :repo_url, presence: true, unless: :tool_asana_intake?

  # Add a user as a member (idempotent)
  def add_member(user)
    members << user unless members.include?(user)
  end

  # Remove a user from the project
  def remove_member(user)
    project_memberships.find_by(user: user)&.destroy
  end

  def member?(user)
    project_memberships.exists?(user: user)
  end

  # Asana integration helpers
  def asana_configured?
    asana_project_gid.present? && asana_workspace_gid.present?
  end

  def asana_access_token
    ENV["ASANA_ACCESS_TOKEN"]
  end
end
