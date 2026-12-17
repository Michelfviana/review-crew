class AgentStep < ApplicationRecord
  ROLES = %w[planner security performance rails_conventions tests reviewer].freeze
  SPECIALIST_ROLES = %w[security performance rails_conventions tests].freeze
  STATUSES = %w[queued running succeeded failed].freeze

  belongs_to :review_run
  has_many :findings, dependent: :destroy

  broadcasts_refreshes_to ->(record) { record.review_run.broadcast_stream }

  enum :role, ROLES.index_by(&:itself), validate: true
  enum :status, STATUSES.index_by(&:itself), default: "queued", validate: true

  validates :role, uniqueness: { scope: :review_run_id }

  scope :specialists, -> { where(role: SPECIALIST_ROLES) }

  def specialist? = SPECIALIST_ROLES.include?(role)

  def finished? = succeeded? || failed?

  # Only one worker moves a queued step to running; duplicates get false.
  def claim!
    with_lock do
      next false unless queued?

      self.output = {}
      start!
      true
    end
  end

  # Back to waiting after a retryable error: not terminal, so fan-in holds.
  def requeue!(message)
    update!(status: "queued", error_message: message, latency_ms: elapsed_ms)
  end

  # Releases the claim of a worker that died. Its call may have been billed,
  # so whatever it had reserved is counted as spent.
  def abandon!
    update!(status: "queued", input_tokens: input_tokens + reserved_tokens, reserved_tokens: 0)
  end

  def start!
    update!(status: "running", started_at: Time.current, finished_at: nil, error_message: nil, latency_ms: nil)
  end

  def succeed!(output: {})
    update!(status: "succeeded", output:, finished_at: Time.current, latency_ms: elapsed_ms)
  end

  def fail!(message)
    update!(status: "failed", error_message: message, finished_at: Time.current, latency_ms: elapsed_ms)
  end

  def record_usage!(response)
    increment(:input_tokens, response.input_tokens.to_i)
    increment(:output_tokens, response.output_tokens.to_i)
    increment(:iterations)
    save!
  end

  private

  def elapsed_ms
    started_at ? ((Time.current - started_at) * 1000).round : nil
  end
end
