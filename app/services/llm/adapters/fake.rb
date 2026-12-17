module Llm
  module Adapters
    # Deterministic stand-in for a real model. It follows the same prompt
    # contract as real providers (see docs/plans), so tests and demos run the
    # real orchestration code path without network access or an API key.
    class Fake
      def chat(system:, messages:, tools: [], max_tokens: 2048)
        tool_names = tools.map(&:name)
        diff = UnifiedDiff.parse(extract_diff(messages))

        call =
          if tool_names.include?("select_specialists") then plan(diff)
          elsif tool_names.include?("submit_report") then report(messages)
          elsif tool_names.include?("submit_findings") then review(system, messages, diff, tool_names)
          end

        respond(call, system, messages)
      end

      private

      def plan(diff)
        roles = FakeRules.specialists_for(diff)
        tool_call("select_specialists", "roles" => roles, "rationale" => "Selected by file types in the diff (fake model).")
      end

      def review(system, messages, diff, tool_names)
        role = system.to_s[/^Role: (\w+)/, 1].to_s
        if tool_names.include?("search_diff") && messages.none? { |m| m.role == :tool }
          tool_call("search_diff", "pattern" => FakeRules::SEARCH_PATTERNS.fetch(role, "."))
        else
          tool_call("submit_findings", "findings" => FakeRules.findings_for(role, diff))
        end
      end

      # Keeps one finding per (file, line, category), the most severe; drops "info".
      def report(messages)
        payload = JSON.parse(messages.reverse.find { |m| m.role == :user }.content[/\{.*\}/m] || "{}")
        candidates = Array(payload["findings"]).reject { |f| f["severity"] == "info" }
        kept = candidates
          .group_by { |f| f.values_at("file_path", "line", "category") }
          .map { |_, group| group.min_by { |f| Finding::SEVERITIES.index(f["severity"]) || 99 } }
        summary = kept.empty? ? "No issues found." : "#{kept.size} issue(s) kept out of #{candidates.size} candidate(s)."
        tool_call("submit_report", "kept_finding_ids" => kept.map { |f| f["id"] }, "summary" => summary)
      end

      def extract_diff(messages)
        messages.filter_map { |m| m.content.to_s[%r{<diff>\n?(.*?)</diff>}m, 1] }.first.to_s
      end

      def tool_call(name, arguments)
        ToolCall.new(id: "fake_#{SecureRandom.hex(6)}", name:, arguments:)
      end

      def respond(call, system, messages)
        input_chars = system.to_s.size + messages.sum { |m| m.content.to_s.size }
        Response.new(
          content: call ? nil : "Nothing to do.",
          tool_calls: Array(call),
          input_tokens: (input_chars / 4.0).ceil,
          output_tokens: call ? (call.arguments.to_json.size / 4.0).ceil : 3,
          stop_reason: call ? "tool_use" : "end_turn"
        )
      end
    end
  end
end
