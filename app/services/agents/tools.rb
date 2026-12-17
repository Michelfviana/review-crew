# Tool definitions shared by every agent and every LLM adapter.
# Structured output is a forced "submit" tool, which works the same way on all providers.
module Agents
  module Tools
    SEVERITY = { "type" => "string", "enum" => Finding::SEVERITIES }.freeze

    SELECT_SPECIALISTS = Llm::Tool.new(
      name: "select_specialists",
      description: "Choose which specialist reviewers should examine this diff.",
      input_schema: {
        "type" => "object",
        "properties" => {
          "roles" => { "type" => "array", "items" => { "type" => "string", "enum" => AgentStep::SPECIALIST_ROLES }, "minItems" => 1 },
          "rationale" => { "type" => "string" }
        },
        "required" => %w[roles rationale]
      }
    )

    SEARCH_DIFF = Llm::Tool.new(
      name: "search_diff",
      description: "Search the added lines of the diff with a case-insensitive regular expression. Returns file, line and text of each match.",
      input_schema: {
        "type" => "object",
        "properties" => { "pattern" => { "type" => "string" } },
        "required" => %w[pattern]
      }
    )

    READ_FILE_DIFF = Llm::Tool.new(
      name: "read_file_diff",
      description: "Return the full diff of a single file.",
      input_schema: {
        "type" => "object",
        "properties" => { "file_path" => { "type" => "string" } },
        "required" => %w[file_path]
      }
    )

    SUBMIT_FINDINGS = Llm::Tool.new(
      name: "submit_findings",
      description: "Submit your findings. Call exactly once, when done. Submit an empty list if there is nothing to report.",
      input_schema: {
        "type" => "object",
        "properties" => {
          "findings" => {
            "type" => "array",
            "items" => {
              "type" => "object",
              "properties" => {
                "severity" => SEVERITY,
                "category" => { "type" => "string" },
                "file_path" => { "type" => "string" },
                "line" => { "type" => "integer" },
                "title" => { "type" => "string" },
                "body" => { "type" => "string" },
                "suggestion" => { "type" => "string" }
              },
              "required" => %w[severity category title body]
            }
          }
        },
        "required" => %w[findings]
      }
    )

    SUBMIT_REPORT = Llm::Tool.new(
      name: "submit_report",
      description: "Submit the consolidated review: ids of the findings to keep (duplicates and false positives removed) and a short summary.",
      input_schema: {
        "type" => "object",
        "properties" => {
          "kept_finding_ids" => { "type" => "array", "items" => { "type" => "integer" } },
          "summary" => { "type" => "string" }
        },
        "required" => %w[kept_finding_ids summary]
      }
    )

    SPECIALIST_TOOLS = [ SEARCH_DIFF, READ_FILE_DIFF, SUBMIT_FINDINGS ].freeze
  end
end
