# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :require_authentication, only: [ :new, :create, :failure ]

  def new
    redirect_to root_path if current_user
  end

  def create
    auth = request.env["omniauth.auth"]
    user = User.from_google_oauth(auth)

    session[:user_id] = user.id
    redirect_to root_path, notice: "Signed in as #{user.name}"
  rescue ActiveRecord::RecordInvalid => e
    redirect_to login_path, alert: "Login failed: #{e.record.errors.full_messages.join(', ')}"
  end

  def destroy
    reset_session
    redirect_to login_path, notice: "Signed out successfully"
  end

  def failure
    redirect_to login_path, alert: "Authentication failed: #{params[:message].humanize}"
  end
end
