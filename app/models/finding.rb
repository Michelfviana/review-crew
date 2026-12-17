class Finding < ApplicationRecord
  SEVERITIES = %w[critical high medium low info].freeze

  belongs_to :review_run
  belongs_to :agent_step

  broadcasts_refreshes_to ->(record) { record.review_run.broadcast_stream }

  enum :severity, SEVERITIES.index_by(&:itself), validate: true

  validates :category, :title, :body, presence: true
  validates :title, length: { maximum: 200 }
  validates :line, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :kept, -> { where(kept: true) }
  # Most severe first; stable by position in the diff.
  scope :ranked, -> {
    order(Arel.sql(sanitize_sql_array([ "array_position(ARRAY[?]::varchar[], severity)", SEVERITIES ])), :file_path, :line)
  }

  def location = [ file_path, line ].compact.join(":").presence
end
