module Llm
  module Adapters
    class Ollama < HttpAdapter
      def chat(system:, messages:, tools: [], max_tokens: 2048)
        payload = {
          model: ENV.fetch("OLLAMA_MODEL", "qwen3:8b"),
          messages: [ { role: "system", content: system.to_s }, *map_history(messages) ],
          stream: false,
          options: { num_predict: max_tokens }
        }
        payload[:tools] = tools.map do |tool|
          { type: "function", function: { name: tool.name, description: tool.description, parameters: tool.input_schema } }
        end if tools.any?

        body = post_json(ENV.fetch("OLLAMA_URL", "http://localhost:11434"), "/api/chat", payload)
        map_response(body)
      end

      private

      def map_history(messages)
        tool_names = {}

        messages.map do |message|
          mapped = { role: message.role.to_s, content: message.content.to_s }
          if message.role == :tool
            mapped[:tool_name] = tool_names.fetch(message.tool_call_id) do
              raise Error, "Ollama tool result has no matching assistant call"
            end
          elsif message.tool_calls.any?
            mapped[:tool_calls] = message.tool_calls.map.with_index do |call, index|
              tool_names[call.id] = call.name
              { type: "function", function: { index:, name: call.name, arguments: call.arguments } }
            end
          end
          mapped
        end
      end

      def map_response(body)
        message = body.fetch("message")

        Response.new(
          content: message["content"].presence,
          tool_calls: message.fetch("tool_calls", []).map do |call|
            function = call.fetch("function")
            ToolCall.new(id: SecureRandom.uuid, name: function.fetch("name"), arguments: function.fetch("arguments"))
          end,
          input_tokens: body.fetch("prompt_eval_count", 0),
          output_tokens: body.fetch("eval_count", 0),
          stop_reason: body["done_reason"]
        )
      end
    end
  end
end
