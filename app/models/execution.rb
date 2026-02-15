# frozen_string_literal: true

class Execution < ApplicationRecord
  belongs_to :request

  # One-time backfill of PR status from GitHub API
  # Skips if already synced (pr_status_synced_at is present)
  def sync_pr_status!
    return if pr_status_synced_at.present?
    return if pr_url.blank?

    client = GithubApi::Client.new
    return unless client.configured?

    begin
      status = client.fetch_full_status(pr_url)
      update!(status)
    rescue GithubApi::Client::Error => e
      Rails.logger.error "[Nova Flow] Failed to sync PR status for execution #{id}: #{e.message}"
    end
  end

  # Merge incoming webhook data, always writes
  def update_from_webhook!(attrs)
    update!(attrs.compact)
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.error "[Nova Flow] Failed to update execution #{id} from webhook: #{e.message}"
  end

  # Check if new commits were pushed since the last review
  def updated_since_last_review?
    pr_last_pushed_at.present? &&
      pr_last_reviewed_at.present? &&
      pr_last_pushed_at > pr_last_reviewed_at
  end

  # Consolidated display state, in priority order
  def pr_display_state
    if pr_state == "merged"
      "merged"
    elsif pr_state == "closed"
      "closed"
    elsif pr_draft?
      "draft"
    elsif pr_review_status == "approved"
      "approved"
    elsif pr_review_status == "changes_requested"
      "changes_requested"
    elsif pr_state == "open"
      "open"
    else
      nil
    end
  end

  # Is this PR a draft?
  def pr_draft?
    pr_draft == true
  end

  # Is CI currently failing?
  def ci_failing?
    pr_checks_status == "failure"
  end

  # Extract PR number from URL (e.g. "https://github.com/org/repo/pull/42" -> 42)
  def pr_number
    return nil unless pr_url.present?
    match = pr_url.match(%r{/pull/(\d+)})
    match ? "##{match[1]}" : nil
  end

  # Extract short repo path from URL (e.g. "org/repo")
  def pr_repo_path
    return nil unless pr_url.present?
    match = pr_url.match(%r{github\.com/([^/]+/[^/]+)/pull/})
    match ? match[1] : nil
  end

  # Most relevant timestamp for display
  def pr_last_activity_at
    [pr_last_pushed_at, pr_last_reviewed_at, pr_merged_at, pr_checks_completed_at, updated_at].compact.max
  end
end
