module Agents
  class Reviewer < Base
    def call
      run_step("reviewer") do |step|
        findings = review_run.findings.includes(:agent_step).order(:id).to_a
        arguments = converse(step, system: Prompts.reviewer, tools: [ Tools::SUBMIT_REPORT ],
                                   terminal: Tools::SUBMIT_REPORT, message: Prompts.findings_message(findings))
        kept = mark_kept(arguments["kept_finding_ids"])
        { "summary" => arguments["summary"].to_s, "kept_finding_ids" => kept }
      end
    end

    private

    # Scoped to this run, so ids from other runs are ignored.
    def mark_kept(ids)
      ids = Array(ids).filter_map { |id| Integer(id.to_s, 10, exception: false) }

      Finding.transaction do
        review_run.findings.update_all(kept: false)
        chosen = review_run.findings.where(id: ids)
        chosen.update_all(kept: true)
        chosen.order(:id).pluck(:id)
      end
    end
  end
end
