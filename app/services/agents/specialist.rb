module Agents
  class Specialist < Base
    TEXT_FIELDS = %w[severity category file_path title body suggestion].freeze
    MAX_LINE = 2**31 - 1
    MAX_TITLE = 200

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
    def persist(step, submitted)
      submitted = [ submitted ].compact unless submitted.is_a?(Array)

      Finding.transaction do
        step.findings.destroy_all
        saved = submitted.count { |raw| save_finding(step, raw) }
        step.findings.reset # destroy_all left it loaded and empty
        { "findings" => saved, "rejected" => submitted.size - saved }
      end
    end

    def save_finding(step, raw)
      return false unless raw.is_a?(Hash)

      finding = Finding.new(attributes_from(raw).merge(review_run:, agent_step: step))
      finding.save
    end

    def attributes_from(raw)
      attributes = TEXT_FIELDS.to_h { |field| [ field, text(raw[field]) ] }
      attributes["title"] = attributes["title"]&.truncate(MAX_TITLE)
      # A bad line number is not worth losing the finding over.
      line = Integer(raw["line"].to_s, 10, exception: false)
      attributes.merge("line" => (line if line&.between?(1, MAX_LINE)))
    end

    # Postgres rejects NUL bytes.
    def text(value) = (value.delete("\u0000") if value.is_a?(String))
  end
end
