module Llm
  module Adapters
    class Anthropic < HttpAdapter
      def chat(system:, messages:, tools: [], max_tokens: 2048)
        api_key = Rails.application.credentials.dig(:anthropic, :api_key).presence || ENV["ANTHROPIC_API_KEY"].presence
        raise ConfigurationError, "Anthropic API key is missing" unless api_key

        payload = {
          model: ENV.fetch("ANTHROPIC_MODEL", "claude-sonnet-5-5"),
          system: system.to_s,
          messages: map_history(messages),
          max_tokens:
        }
        payload[:tools] = tools.map(&:to_h) if tools.any?

        body = post_json("https://api.anthropic.com", "/v1/messages", payload,
          headers: { "x-api-key" => api_key, "anthropic-version" => "2026-10-21" })
        map_response(body)
      end

      private

      def map_history(messages)
        messages.chunk { |message| message.role == :tool }.flat_map do |tool_results, group|
          if tool_results
            [ { role: "user", content: group.map { |message| tool_result(message) } } ]
          else
            group.map { |message| map_message(message) }
          end
        end
      end

      def tool_result(message)
        { type: "tool_result", tool_use_id: message.tool_call_id, content: message.content.to_s }
      end

      def map_message(message)
        return { role: message.role.to_s, content: message.content.to_s } if message.tool_calls.empty?

        content = []
        content << { type: "text", text: message.content } if message.content.present?
        content.concat(message.tool_calls.map do |call|
          { type: "tool_use", id: call.id, name: call.name, input: call.arguments }
        end)
        { role: message.role.to_s, content: }
      end

      def map_response(body)
        blocks = response_field(body, "content", Array)
        usage = response_field(body, "usage", Hash, default: {})
        input_tokens = %w[input_tokens cache_creation_input_tokens cache_read_input_tokens].sum do |key|
          token_count(usage, key)
        end
        text = []
        calls = blocks.filter_map do |block|
          invalid_response! unless block.is_a?(Hash)

          case response_field(block, "type", String)
          when "text"
            text << response_field(block, "text", String)
            nil
          when "tool_use"
            ToolCall.new(id: response_field(block, "id", String), name: response_field(block, "name", String),
              arguments: response_field(block, "input", Hash))
          end
        end

        Response.new(
          content: text.join.presence,
          tool_calls: calls,
          input_tokens:,
          output_tokens: token_count(usage, "output_tokens"),
          stop_reason: stop_reason(body["stop_reason"])
        )
      end
    end
  end
end
