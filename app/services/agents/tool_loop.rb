module Agents
  # Drives one conversation until the model calls its terminal tool and returns
  # that call's arguments.
  class ToolLoop
    MAX_ITERATIONS = 6
    MAX_TOKENS = 4096
    # Deliberately low (real text averages about 4 bytes per token) to over-reserve.
    BYTES_PER_TOKEN = 3

    def initialize(review_run:, step:, llm:, system:, tools:, terminal:)
      @review_run = review_run
      @step = step
      @llm = llm
      @system = system
      @tools = tools
      @terminal = terminal
    end

    def call(user_message)
      messages = [ Llm::Message.new(role: :user, content: user_message) ]

      MAX_ITERATIONS.times do
        response = chat(messages)
        final = response.tool_calls.find { |call| call.name == terminal.name && argument_error(terminal, call).nil? }
        return final.arguments if final

        messages.concat(follow_up(response))
      end

      raise IterationLimit, "#{terminal.name} not called with valid arguments after #{MAX_ITERATIONS} iterations"
    end

    private

    attr_reader :review_run, :step, :llm, :system, :tools, :terminal

    # Reserves the worst case before calling, then settles to the real usage.
    def chat(messages)
      reserved = Llm.output_ceiling(review_run.llm_provider, MAX_TOKENS) + input_estimate(messages)
      unless review_run.reserve_tokens(step, reserved)
        raise BudgetExceeded, "token budget of #{review_run.token_budget} exhausted"
      end

      begin
        response = llm.chat(system:, messages: messages.dup, tools:, max_tokens: MAX_TOKENS)
      rescue Llm::Timeout, Llm::InvalidResponse
        spend(reserved) # the provider may have billed a call we cannot see
        raise
      rescue StandardError
        release(reserved)
        raise
      end

      AgentStep.transaction do
        release(reserved)
        step.record_usage!(response)
      end
      response
    end

    def release(reserved) = AgentStep.update_counters(step.id, reserved_tokens: -reserved, touch: true)

    def spend(reserved)
      AgentStep.update_counters(step.id, reserved_tokens: -reserved, input_tokens: reserved, touch: true)
    end

    def input_estimate(messages)
      bytes = system.bytesize + tools.sum { |tool| JSON.generate(tool.to_h).bytesize }
      bytes += messages.sum do |message|
        message.content.to_s.bytesize + message.tool_calls.sum { |call| JSON.generate(call.arguments).bytesize }
      end
      bytes.fdiv(BYTES_PER_TOKEN).ceil
    end

    # The assistant turn plus one result per requested tool, or a reminder when
    # the model answered in plain text.
    def follow_up(response)
      if response.tool_calls.empty?
        return [
          Llm::Message.new(role: :assistant, content: response.content.presence || "(no answer)"),
          Llm::Message.new(role: :user, content: Prompts.reminder(terminal.name))
        ]
      end

      results = response.tool_calls.map do |call|
        Llm::Message.new(role: :tool, content: dispatch(call), tool_call_id: call.id)
      end
      [ Llm::Message.new(role: :assistant, content: response.content, tool_calls: response.tool_calls), *results ]
    end

    # Runs only what this role was offered, with arguments matching its schema.
    def dispatch(call)
      tool = tools.find { |offered| offered.name == call.name }
      return error_result("tool not available: #{call.name.to_s.truncate(100)}") unless tool

      problem = argument_error(tool, call)
      return error_result("invalid arguments: #{problem}") if problem

      diff_tools.call(call)
    end

    # The terminal tool's list items are filtered one by one by the agent, so a
    # single bad finding does not reject the whole submission.
    def argument_error(tool, call)
      Arguments.error(tool.input_schema, call.arguments, lenient_items: tool.name == terminal.name)
    end

    def error_result(message) = JSON.generate("error" => message)

    def diff_tools = @diff_tools ||= DiffTools.new(UnifiedDiff.parse(review_run.diff))
  end
end
