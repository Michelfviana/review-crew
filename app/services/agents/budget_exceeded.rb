module Agents
  # The run already spent its token budget; no further LLM calls are made.
  class BudgetExceeded < StandardError; end
end
