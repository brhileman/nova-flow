# frozen_string_literal: true

class IntakePlan < ApplicationRecord
  belongs_to :intake_request
  belongs_to :created_by, class_name: "User", optional: true

  before_create :set_version

  private

  def set_version
    self.version = (intake_request.intake_plans.maximum(:version) || 0) + 1
  end
end
