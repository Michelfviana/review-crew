class ReviewRun < ApplicationRecord
  STATUSES = %w[pending planning reviewing consolidating completed failed].freeze
  TERMINAL_STATUSES = %w[completed failed].freeze
  # Allowed forward transitions; any non-terminal state may also fail.
  TRANSITIONS = {
    "pending" => %w[planning],
    "planning" => %w[reviewing],
    "reviewing" => %w[consolidating],
    "consolidating" => %w[completed]
  }.freeze
  MAX_DIFF_BYTES = 200_000

  class InvalidTransition < StandardError; end

  belongs_to :user
  has_many :agent_steps, dependent: :destroy
  has_many :findings, dependent: :destroy

  enum :status, STATUSES.index_by(&:itself), default: "pending", validate: true
  enum :llm_provider, Llm::PROVIDERS.index_by(&:itself), prefix: :provider, validate: true

  # Refreshes go to a name that is never signed or sent to a browser, so only
  # ReviewRunChannel (which checks ownership) can stream it.
  broadcasts_refreshes_to ->(run) { run.broadcast_stream }

  validates :title, presence: true, length: { maximum: 120 }
  validates :diff, presence: true
  validate :diff_within_limit, if: :diff_changed?
  validates :token_budget, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 1_000_000 }
  validate :provider_available, on: :create

  scope :recent, -> { order(created_at: :desc) }

  def terminal? = TERMINAL_STATUSES.include?(status)

  def transition_to!(new_status, error_message: nil)
    new_status = new_status.to_s
    allowed = TRANSITIONS.fetch(status, []) + (terminal? ? [] : %w[failed])
    raise InvalidTransition, "#{status} -> #{new_status}" unless allowed.include?(new_status)

    attrs = { status: new_status }
    attrs[:started_at] = Time.current if status == "pending"
    attrs[:finished_at] = Time.current if TERMINAL_STATUSES.include?(new_status)
    attrs[:error_message] = error_message if error_message
    update!(attrs)
  end

  # Idempotent: a run that already ended keeps its outcome.
  def fail!(message)
    with_lock { transition_to!(:failed, error_message: message) unless terminal? }
  end

  def broadcast_stream = "review_run:#{id}:owner_only"

  def tokens_used = agent_steps.sum("input_tokens + output_tokens")

  # Holds +amount+ tokens of the budget for one LLM call by +step+, so parallel
  # agents cannot spend the same remainder. The row lock serialises the check.
  # Returns false when the reservation does not fit.
  def reserve_tokens(step, amount)
    transaction do
      budget = self.class.lock.where(id:).pick(:token_budget)
      committed = agent_steps.sum("input_tokens + output_tokens + reserved_tokens")
      next false if committed + amount > budget

      AgentStep.update_counters(step.id, reserved_tokens: amount, touch: true)
      true
    end
  end

  def budget_exceeded? = tokens_used >= token_budget

  def provider_available
    return if llm_provider.blank? || Llm.available?(llm_provider)

    errors.add(:llm_provider, "is not enabled on this server")
  end

  def duration
    return unless started_at

    (finished_at || Time.current) - started_at
  end

  private

  def diff_within_limit
    return if diff.to_s.bytesize <= MAX_DIFF_BYTES

    errors.add(:diff, "is too large (maximum is #{MAX_DIFF_BYTES} bytes)")
  end
end
