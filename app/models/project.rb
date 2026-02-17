# frozen_string_literal: true

class Project < ApplicationRecord
  has_many :requests, dependent: :destroy
  has_many :request_groups, dependent: :destroy
  has_many :decomposition_plans, dependent: :destroy
  has_many :project_memberships, dependent: :destroy
  has_many :members, through: :project_memberships, source: :user

  validates :name, presence: true
  validates :repo_url, presence: true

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

end
