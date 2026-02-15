# frozen_string_literal: true

module GithubApi
  class Client
    BASE_URL = "https://api.github.com"

    class Error < StandardError; end
    class AuthenticationError < Error; end
    class NotFoundError < Error; end

    def initialize(token = ENV["GITHUB_TOKEN"])
      @token = token
      @conn = Faraday.new(url: BASE_URL) do |f|
        f.request :json
        f.response :json
        f.request :authorization, "token", token if token.present?
        f.headers["Accept"] = "application/vnd.github+json"
        f.headers["X-GitHub-Api-Version"] = "2022-11-28"
        f.adapter Faraday.default_adapter
      end
    end

    def configured?
      @token.present?
    end

    # Extracts owner, repo, pr_number from a GitHub PR URL
    # @param url [String] e.g. "https://github.com/org/repo/pull/42"
    # @return [Hash] { owner:, repo:, pr_number: }
    def self.parse_pr_url(url)
      match = url&.match(%r{github\.com/([^/]+)/([^/]+)/pull/(\d+)})
      return nil unless match

      { owner: match[1], repo: match[2], pr_number: match[3].to_i }
    end

    # Fetch PR details
    # @param pr_url [String] GitHub PR URL
    # @return [Hash] PR data including state, merged_at, head SHA, head branch, commits
    def fetch_pr(pr_url)
      parsed = self.class.parse_pr_url(pr_url)
      raise Error, "Invalid PR URL: #{pr_url}" unless parsed

      response = @conn.get("/repos/#{parsed[:owner]}/#{parsed[:repo]}/pulls/#{parsed[:pr_number]}")
      data = handle_response(response)

      {
        state: data["merged"] ? "merged" : data["state"],
        merged_at: data["merged_at"],
        head_sha: data.dig("head", "sha"),
        head_branch: data.dig("head", "ref"),
        commit_count: data["commits"],
        title: data["title"],
        draft: data["draft"] || false
      }
    end

    # Fetch the latest review verdict for a PR
    # @param pr_url [String] GitHub PR URL
    # @return [String] "approved", "changes_requested", or "pending"
    def fetch_reviews(pr_url)
      parsed = self.class.parse_pr_url(pr_url)
      raise Error, "Invalid PR URL: #{pr_url}" unless parsed

      response = @conn.get("/repos/#{parsed[:owner]}/#{parsed[:repo]}/pulls/#{parsed[:pr_number]}/reviews")
      reviews = handle_response(response)

      # Find the latest non-comment review from each reviewer, pick the most recent decisive one
      latest_reviews = reviews
        .select { |r| %w[APPROVED CHANGES_REQUESTED].include?(r["state"]) }
        .sort_by { |r| r["submitted_at"] || "" }

      return "pending" if latest_reviews.empty?

      # If any reviewer requested changes (and it's the latest from them), that takes priority
      last_review = latest_reviews.last
      case last_review["state"]
      when "APPROVED" then "approved"
      when "CHANGES_REQUESTED" then "changes_requested"
      else "pending"
      end
    end

    # Fetch check suites for a commit
    # @param owner [String]
    # @param repo [String]
    # @param sha [String]
    # @return [String] "success", "failure", "pending"
    def fetch_check_suites(owner, repo, sha)
      response = @conn.get("/repos/#{owner}/#{repo}/commits/#{sha}/check-suites")
      data = handle_response(response)
      suites = data["check_suites"] || []

      return "pending" if suites.empty?

      # If any suite failed, overall is failure
      conclusions = suites.map { |s| s["conclusion"] }.compact
      return "pending" if conclusions.empty?

      if conclusions.include?("failure") || conclusions.include?("timed_out")
        "failure"
      elsif conclusions.all? { |c| c == "success" || c == "neutral" || c == "skipped" }
        "success"
      else
        "pending"
      end
    end

    # Combines all status fetches into a single hash for backfill
    # @param pr_url [String] GitHub PR URL
    # @return [Hash] All status fields
    def fetch_full_status(pr_url)
      pr_data = fetch_pr(pr_url)
      review_status = fetch_reviews(pr_url)

      checks_status = "pending"
      if pr_data[:head_sha].present?
        parsed = self.class.parse_pr_url(pr_url)
        checks_status = fetch_check_suites(parsed[:owner], parsed[:repo], pr_data[:head_sha])
      end

      {
        pr_state: pr_data[:state],
        pr_merged_at: pr_data[:merged_at],
        pr_head_sha: pr_data[:head_sha],
        pr_head_branch: pr_data[:head_branch],
        pr_commit_count: pr_data[:commit_count],
        pr_review_status: review_status,
        pr_checks_status: checks_status,
        pr_title: pr_data[:title],
        pr_draft: pr_data[:draft],
        pr_checks_completed_at: %w[success failure].include?(checks_status) ? Time.current : nil,
        pr_status_synced_at: Time.current
      }
    end

    # ---- CI Failure Detail Methods (for Fix CI flow) ----

    # Fetch check runs for a check suite
    # @param owner [String]
    # @param repo [String]
    # @param suite_id [Integer]
    # @return [Array<Hash>] Check runs with output details
    def fetch_check_runs(owner, repo, suite_id)
      response = @conn.get("/repos/#{owner}/#{repo}/check-suites/#{suite_id}/check-runs")
      data = handle_response(response)
      data["check_runs"] || []
    end

    # Fetch job logs (raw text output)
    # @param owner [String]
    # @param repo [String]
    # @param job_id [Integer]
    # @return [String] Raw log output
    def fetch_job_logs(owner, repo, job_id)
      # GitHub returns a 302 redirect to the log URL; Faraday follows it
      response = @conn.get("/repos/#{owner}/#{repo}/actions/jobs/#{job_id}/logs") do |req|
        req.headers["Accept"] = "application/vnd.github+json"
      end

      if response.status == 200
        response.body.is_a?(String) ? response.body : response.body.to_s
      else
        nil
      end
    rescue StandardError => e
      Rails.logger.warn "[GithubApi] Failed to fetch job logs: #{e.message}"
      nil
    end

    # Orchestrates failure detail fetching for a PR
    # Finds failing check runs, collects annotations and log excerpts
    # @param pr_url [String] GitHub PR URL
    # @return [Hash] { summary: String, failures: Array<Hash> }
    def fetch_failure_details(pr_url)
      parsed = self.class.parse_pr_url(pr_url)
      raise Error, "Invalid PR URL: #{pr_url}" unless parsed

      pr_data = fetch_pr(pr_url)
      return { summary: "No head SHA found", failures: [] } unless pr_data[:head_sha]

      owner = parsed[:owner]
      repo = parsed[:repo]
      sha = pr_data[:head_sha]

      # Get check suites
      response = @conn.get("/repos/#{owner}/#{repo}/commits/#{sha}/check-suites")
      suites_data = handle_response(response)
      suites = suites_data["check_suites"] || []

      failures = []

      suites.each do |suite|
        next unless %w[failure timed_out].include?(suite["conclusion"])

        # Get check runs for this failing suite
        runs = fetch_check_runs(owner, repo, suite["id"])
        runs.each do |run|
          next unless %w[failure timed_out].include?(run["conclusion"])

          failure = {
            name: run["name"],
            conclusion: run["conclusion"],
            summary: run.dig("output", "summary"),
            annotations: []
          }

          # Get annotations (file-level errors)
          if run.dig("output", "annotations_count")&.positive?
            annotations_response = @conn.get("/repos/#{owner}/#{repo}/check-runs/#{run["id"]}/annotations")
            annotations = handle_response(annotations_response)
            failure[:annotations] = (annotations || []).map do |a|
              {
                path: a["path"],
                start_line: a["start_line"],
                end_line: a["end_line"],
                annotation_level: a["annotation_level"],
                message: a["message"]
              }
            end
          end

          # Try to fetch job log excerpt (truncated to keep it manageable)
          log = fetch_job_logs(owner, repo, run["id"])
          if log.present?
            # Extract last ~100 lines which usually contain the error
            lines = log.split("\n")
            failure[:log_excerpt] = lines.last(100).join("\n")
          end

          failures << failure
        end
      end

      # Build summary text
      summary = build_failure_summary(failures)
      { summary: summary, failures: failures }
    rescue Error => e
      { summary: "Failed to fetch CI details: #{e.message}", failures: [] }
    end

    private

    def handle_response(response)
      case response.status
      when 200, 201
        response.body
      when 401, 403
        raise AuthenticationError, "GitHub authentication failed (#{response.status})"
      when 404
        raise NotFoundError, "GitHub resource not found"
      else
        raise Error, "GitHub API error: #{response.status} - #{response.body}"
      end
    end

    def build_failure_summary(failures)
      return "No failing checks found" if failures.empty?

      lines = []
      failures.each do |f|
        lines << "**#{f[:name]} (#{f[:conclusion]}):**"
        lines << ""

        if f[:annotations].any?
          f[:annotations].each do |a|
            lines << "- `#{a[:path]}:#{a[:start_line]}` -- #{a[:message]}"
          end
        elsif f[:summary].present?
          lines << f[:summary]
        elsif f[:log_excerpt].present?
          # Show a brief excerpt
          excerpt_lines = f[:log_excerpt].split("\n").last(20)
          lines << "```"
          lines << excerpt_lines.join("\n")
          lines << "```"
        else
          lines << "- No detailed error information available"
        end
        lines << ""
      end

      lines.join("\n")
    end
  end
end
