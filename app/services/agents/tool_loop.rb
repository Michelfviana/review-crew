module Agents
  # Drives one conversation until the model calls its terminal tool and returns
  # that call's arguments.
  class ToolLoop
    MAX_ITERATIONS = 6
    MAX_TOKENS = 4096

    def initialize(review_run:, step:, llm:, system:, tools:, terminal:)
      @review_run = review_run
      @step = step
      @llm = llm
      @system = system
      @tools = tools
      @terminal = terminal.name
    end

    def call(user_message)
      messages = [ Llm::Message.new(role: :user, content: user_message) ]

      MAX_ITERATIONS.times do
        response = chat(messages)
        final = response.tool_call(terminal)
        return final.arguments if final

        messages.concat(follow_up(response))
      end

      raise IterationLimit, "#{terminal} not called after #{MAX_ITERATIONS} iterations"
    end

    private

    attr_reader :review_run, :step, :llm, :system, :tools, :terminal

    def chat(messages)
      if review_run.budget_exceeded?
        raise BudgetExceeded, "token budget of #{review_run.token_budget} exhausted"
      end

      llm.chat(system:, messages: messages.dup, tools:, max_tokens: MAX_TOKENS)
         .tap { |response| step.record_usage!(response) }
    end

    # The assistant turn plus one result per requested tool, or a reminder when
    # the model answered in plain text.
    def follow_up(response)
      if response.tool_calls.empty?
        return [
          Llm::Message.new(role: :assistant, content: response.content.presence || "(no answer)"),
          Llm::Message.new(role: :user, content: Prompts.reminder(terminal))
        ]
      end

      results = response.tool_calls.map do |call|
        Llm::Message.new(role: :tool, content: diff_tools.call(call), tool_call_id: call.id)
      end
      [ Llm::Message.new(role: :assistant, content: response.content, tool_calls: response.tool_calls), *results ]
    end

    def diff_tools = @diff_tools ||= DiffTools.new(UnifiedDiff.parse(review_run.diff))
  end
end
