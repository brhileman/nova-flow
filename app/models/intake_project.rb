# frozen_string_literal: true

class IntakeProject < ApplicationRecord
  has_many :intake_project_memberships, dependent: :destroy
  has_many :members, through: :intake_project_memberships, source: :user
  has_many :intake_requests, dependent: :destroy

  validates :name, presence: true

  def add_member(user)
    members << user unless members.include?(user)
  end

  def remove_member(user)
    intake_project_memberships.find_by(user: user)&.destroy
  end

  def member?(user)
    intake_project_memberships.exists?(user: user)
  end

  def asana_configured?
    asana_project_gid.present? && asana_workspace_gid.present?
  end

  def asana_access_token
    ENV["ASANA_ACCESS_TOKEN"]
  end
end
