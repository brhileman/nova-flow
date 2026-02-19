# frozen_string_literal: true

class ProjectMembershipsController < ApplicationController
  before_action :set_project

  # POST /projects/:project_id/memberships
  def create
    email = params[:email]&.strip&.downcase

    if email.blank?
      redirect_to project_path(@project), alert: "Please enter an email address."
      return
    end

    unless email.end_with?("@launchpadlab.com")
      redirect_to project_path(@project), alert: "Only @launchpadlab.com emails can be added."
      return
    end

    user = User.find_by(email: email)

    unless user
      # Create a stub user that will be populated on their first Google login
      user = User.create!(
        email: email,
        name: email.split("@").first.titleize
      )
    end

    if @project.member?(user)
      redirect_to project_path(@project), alert: "#{user.name} is already a member."
    else
      @project.add_member(user)
      redirect_to project_path(@project), notice: "#{user.name} has been added to the project."
    end
  end

  # POST /projects/:project_id/memberships/join
  def join
    if @project.member?(current_user)
      redirect_to project_path(@project), notice: "You are already a member."
    else
      @project.add_member(current_user)
      redirect_to project_path(@project), notice: "You have joined #{@project.name}."
    end
  end

  # DELETE /projects/:project_id/memberships/:id
  def destroy
    membership = @project.project_memberships.find(params[:id])

    if membership.user == current_user
      redirect_to project_path(@project), alert: "You can't remove yourself from the project."
      return
    end

    name = membership.user.name
    membership.destroy
    redirect_to project_path(@project), notice: "#{name} has been removed from the project."
  end

  private

  def set_project
    @project = Project.find(params[:project_id])
  end
end
