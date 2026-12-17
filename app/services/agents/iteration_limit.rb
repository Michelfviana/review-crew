module Agents
  # The model never called its terminal tool within ToolLoop::MAX_ITERATIONS.
  class IterationLimit < StandardError; end
end
