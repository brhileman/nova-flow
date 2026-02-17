# frozen_string_literal: true

class IntakeProjectMembership < ApplicationRecord
  belongs_to :intake_project
  belongs_to :user
end
