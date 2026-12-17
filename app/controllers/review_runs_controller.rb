class ReviewRunsController < ApplicationController
  helper_method :paid_usage_policy

  SAMPLE_DIFF_PATH = Rails.root.join("config/sample_diffs/risky.diff")

  rate_limit to: 10, within: 1.minute, only: :create, with: -> { render_throttled }

  def index
    # The diff can be large and the list never shows it.
    @review_runs = Current.user.review_runs.recent.select(ReviewRun.column_names - %w[diff]).to_a
    ids = @review_runs.map(&:id)
    @token_totals = AgentStep.where(review_run_id: ids).group(:review_run_id).sum("input_tokens + output_tokens")
    @finding_counts = Finding.kept.where(review_run_id: ids).group(:review_run_id).count
  end

  def new
    @review_run = Current.user.review_runs.new
    @review_run.diff = SAMPLE_DIFF_PATH.read if params[:sample]
  end

  def create
    @review_run = Current.user.review_runs.new(review_run_params)

    if paid_usage_policy.save(@review_run)
      ReviewRunJob.perform_later(@review_run)
      # nosemgrep: ruby.rails.security.audit.xss.avoid-redirect.avoid-redirect -- record scoped to Current.user, resolves to its own path
      redirect_to @review_run
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
    @review_run = Current.user.review_runs.find(params.expect(:id))
    @steps = @review_run.agent_steps.to_a.sort_by { |step| AgentStep::ROLES.index(step.role) }
    @findings = @review_run.findings.ranked.includes(:agent_step).to_a
  end

  private
    def paid_usage_policy = @paid_usage_policy ||= PaidUsagePolicy.new(Current.user)

    def review_run_params
      params.expect(review_run: [ :title, :diff, :llm_provider ])
    end

    def render_throttled
      @review_run = Current.user.review_runs.new(review_run_params)
      flash.now[:alert] = "You can start 10 reviews per minute. Wait a moment and try again."
      render :new, status: :too_many_requests
    end
end
