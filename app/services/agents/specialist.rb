module Agents
  class Specialist < Base
    TEXT_FIELDS = %w[severity category file_path title body suggestion].freeze
    MAX_LINE = 2**31 - 1
    MAX_TITLE = 200
    MAX_FINDINGS = 50
    MAX_LENGTHS = { "category" => 100, "file_path" => 500, "title" => MAX_TITLE, "body" => 2_000, "suggestion" => 2_000 }.freeze

    def initialize(review_run, role:, llm:)
      super(review_run, llm:)
      @role = role.to_s
      raise ArgumentError, "unknown specialist role: #{role.inspect}" unless AgentStep::SPECIALIST_ROLES.include?(@role)
    end

    def call
      run_step(role) do |step|
        arguments = converse(step, system: Prompts.specialist(role), tools: Tools::SPECIALIST_TOOLS,
                                   terminal: Tools::SUBMIT_FINDINGS, message: Prompts.diff_message(review_run.diff))
        persist(step, arguments["findings"])
      end
    end

    private

    attr_reader :role

    # Replaces the findings of an earlier attempt, so a retried job never duplicates.
    # Over the cap, the most severe are kept, in the order they were submitted.
    def persist(step, submitted)
      valid = submitted.filter_map { |raw| build_finding(step, raw) }
      kept = valid.each_with_index
                  .sort_by { |finding, index| [ Finding::SEVERITIES.index(finding.severity), index ] }
                  .first(MAX_FINDINGS).sort_by(&:last).map(&:first)

      Finding.transaction do
        step.findings.destroy_all
        kept.each(&:save!)
        step.findings.reset # destroy_all left it loaded and empty
      end

      result = { "findings" => kept.size, "rejected" => submitted.size - valid.size }
      result["dropped"] = valid.size - kept.size if valid.size > kept.size
      result
    end

    def build_finding(step, raw)
      return unless raw.is_a?(Hash)

      finding = Finding.new(attributes_from(raw).merge(review_run:, agent_step: step))
      finding if finding.valid?
    end

    def attributes_from(raw)
      attributes = TEXT_FIELDS.to_h { |field| [ field, text(raw[field]) ] }
      MAX_LENGTHS.each { |field, max| attributes[field] = attributes[field]&.truncate(max) }
      # A bad line number is not worth losing the finding over.
      line = Integer(raw["line"].to_s, 10, exception: false)
      attributes.merge("line" => (line if line&.between?(1, MAX_LINE)))
    end

    # Postgres rejects NUL bytes.
    def text(value) = (value.delete("\u0000") if value.is_a?(String))
  end
end
