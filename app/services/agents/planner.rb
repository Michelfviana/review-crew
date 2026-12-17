module Agents
  class Planner < Base
    # The selected roles, or nil when the step did not succeed (see run_step).
    def call
      step = run_step("planner") do |s|
        arguments = converse(s, system: Prompts.planner, tools: [ Tools::SELECT_SPECIALISTS ],
                                terminal: Tools::SELECT_SPECIALISTS, message: Prompts.diff_message(review_run.diff))
        { "roles" => known_roles(arguments["roles"]), "rationale" => arguments["rationale"].to_s }
      end
      step.output["roles"] if step.succeeded?
    end

    private

    def known_roles(requested)
      (AgentStep::SPECIALIST_ROLES & Array(requested)).presence || AgentStep::SPECIALIST_ROLES.dup
    end
  end
end
