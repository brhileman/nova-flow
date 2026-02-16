# frozen_string_literal: true

class WebhooksController < ApplicationController
  skip_before_action :require_authentication
  skip_forgery_protection

  # POST /webhooks/github
  def github
    @raw_body = request.raw_post

    unless verify_github_signature
      head :forbidden
      return
    end

    event = request.headers["X-GitHub-Event"]
    payload = JSON.parse(@raw_body)

    case event
    when "pull_request"
      handle_pull_request(payload)
    when "pull_request_review"
      handle_pull_request_review(payload)
    when "check_suite"
      handle_check_suite(payload)
    when "push"
      handle_push(payload)
    end

    head :ok
  rescue JSON::ParserError
    head :bad_request
  end

  private

  def verify_github_signature
    secret = ENV["GITHUB_WEBHOOK_SECRET"]
    return false if secret.blank?

    signature = request.headers["X-Hub-Signature-256"]
    return false if signature.blank?

    expected = "sha256=" + OpenSSL::HMAC.hexdigest("SHA256", secret, @raw_body)
    ActiveSupport::SecurityUtils.secure_compare(expected, signature)
  end

  # Handle pull_request events (opened, closed, reopened, synchronize, ready_for_review)
  def handle_pull_request(payload)
    action = payload["action"]
    pr = payload["pull_request"]
    pr_url = pr["html_url"]

    execution = find_execution_by_pr_url(pr_url)
    return unless execution

    attrs = {
      pr_head_branch: pr.dig("head", "ref"),
      pr_head_sha: pr.dig("head", "sha"),
      pr_title: pr["title"],
      pr_draft: pr["draft"] || false
    }

    case action
    when "opened", "reopened"
      attrs[:pr_state] = "open"
    when "ready_for_review"
      attrs[:pr_state] = "open"
      attrs[:pr_draft] = false
    when "converted_to_draft"
      attrs[:pr_draft] = true
    when "closed"
      if pr["merged"]
        attrs[:pr_state] = "merged"
        attrs[:pr_merged_at] = pr["merged_at"]
      else
        attrs[:pr_state] = "closed"
      end
    when "synchronize"
      # New commits pushed
      attrs[:pr_commit_count] = pr["commits"]
      attrs[:pr_last_pushed_at] = Time.current
      attrs[:pr_checks_status] = "pending" # Reset CI status since new code was pushed
      attrs[:pr_head_sha] = pr.dig("head", "sha")
    end

    execution.update_from_webhook!(attrs)

    # Trigger request state transitions based on PR events
    req = execution.request
    case action
    when "closed"
      if pr["merged"] && req.may_merge_pr?
        req.merge_pr!
      elsif req.may_close_pr?
        req.close_pr!
      end
    when "reopened"
      req.reopen_pr! if req.may_reopen_pr?
    end

    execution.broadcast_pr_update
  end

  # Handle pull_request_review events (submitted, dismissed)
  def handle_pull_request_review(payload)
    action = payload["action"]
    review = payload["review"]
    pr = payload["pull_request"]
    pr_url = pr["html_url"]

    execution = find_execution_by_pr_url(pr_url)
    return unless execution

    attrs = { pr_last_reviewed_at: Time.current }

    case action
    when "submitted"
      case review["state"]
      when "approved"
        attrs[:pr_review_status] = "approved"
      when "changes_requested"
        attrs[:pr_review_status] = "changes_requested"
      end
    when "dismissed"
      attrs[:pr_review_status] = "pending"
    end

    execution.update_from_webhook!(attrs)

    # Trigger request state transitions based on review events
    req = execution.request
    case action
    when "submitted"
      case review["state"]
      when "changes_requested"
        req.request_changes! if req.may_request_changes?
      when "approved"
        req.approve_pr! if req.may_approve_pr?
      end
    when "dismissed"
      req.approve_pr! if req.may_approve_pr? # Dismissal clears the review
    end

    execution.broadcast_pr_update
  end

  # Handle check_suite events (completed)
  def handle_check_suite(payload)
    return unless payload["action"] == "completed"

    suite = payload["check_suite"]
    sha = suite.dig("head_sha")
    conclusion = suite["conclusion"]

    # Try to match by head SHA
    execution = Execution.find_by(pr_head_sha: sha)

    # Fallback: try to match via associated PRs in the payload
    if execution.nil? && suite["pull_requests"].present?
      suite["pull_requests"].each do |pr|
        pr_url = pr["url"]&.gsub("api.github.com/repos", "github.com")&.gsub("/pulls/", "/pull/")
        execution = find_execution_by_pr_url(pr_url) if pr_url
        break if execution
      end
    end

    return unless execution

    checks_status = case conclusion
    when "success"
      "success"
    when "failure", "timed_out"
      "failure"
    when "neutral", "skipped"
      "neutral"
    else
      "pending"
    end

    attrs = {
      pr_checks_status: checks_status,
      pr_checks_completed_at: Time.current
    }

    # If failure, store brief note from the payload
    if checks_status == "failure"
      app = suite.dig("app", "name") || "CI"
      attrs[:pr_checks_summary] = "#{app} check suite failed (#{conclusion})"
    end

    execution.update_from_webhook!(attrs)
    execution.broadcast_pr_update
  end

  # Handle push events
  def handle_push(payload)
    ref = payload["ref"] # e.g. "refs/heads/feature-branch"
    branch = ref&.sub("refs/heads/", "")
    sha = payload["after"]
    commits = payload["commits"] || []

    return if branch.blank?

    # Match by head branch
    executions = Execution.where(pr_head_branch: branch)
    executions.each do |execution|
      execution.update_from_webhook!(
        pr_last_pushed_at: Time.current,
        pr_commit_count: (execution.pr_commit_count || 0) + commits.size,
        pr_head_sha: sha
      )
      execution.broadcast_pr_update
    end
  end

  def find_execution_by_pr_url(url)
    return nil if url.blank?
    Execution.find_by(pr_url: url)
  end
end
