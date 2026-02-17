# frozen_string_literal: true

class User < ApplicationRecord
  has_many :project_memberships, dependent: :destroy
  has_many :projects, through: :project_memberships

  has_many :intake_project_memberships, dependent: :destroy
  has_many :intake_projects, through: :intake_project_memberships

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true,
            format: { with: /\A.+@launchpadlab\.com\z/, message: "must be a LaunchPad Lab email" }
  validates :google_uid, uniqueness: true, allow_nil: true

  # Find or create a user from Google OAuth data
  def self.from_google_oauth(auth)
    where(google_uid: auth.uid).first_or_initialize.tap do |user|
      user.google_uid = auth.uid
      user.email = auth.info.email
      user.name = auth.info.name
      user.avatar_url = auth.info.image
      user.save!
    end
  end

  # Display initials for avatar fallback
  def initials
    name.split.map(&:first).join.upcase[0, 2]
  end
end
