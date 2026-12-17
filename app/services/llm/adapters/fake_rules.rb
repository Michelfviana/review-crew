module Llm
  module Adapters
    # Deterministic review heuristics used by the Fake adapter, so the whole
    # agent flow runs (and demos) without any API key.
    module FakeRules
      Rule = Data.define(:pattern, :severity, :category, :title, :body, :suggestion)

      RULES = {
        "security" => [
          Rule.new(/\beval\(/, "critical", "code-injection", "Use of eval",
                   "eval executes arbitrary Ruby; with any user input this is remote code execution.",
                   "Replace eval with explicit dispatch (e.g. public_send against an allowlist)."),
          Rule.new(/params\.permit!/, "high", "mass-assignment", "Unrestricted params.permit!",
                   "permit! allows every attribute, including admin flags and foreign keys.",
                   "List the allowed attributes with params.expect / params.require(...).permit(...)."),
          Rule.new(/(where|order|find_by_sql|joins)\(\s*["'].*#\{/, "critical", "sql-injection", "String interpolation in SQL",
                   "Interpolating values into SQL fragments allows SQL injection.",
                   "Use bind parameters: where(\"name = ?\", value) or hash conditions."),
          Rule.new(/\.html_safe\b|\braw\(/, "high", "xss", "Output marked as HTML-safe",
                   "html_safe/raw disables escaping; user content here becomes stored XSS.",
                   "Escape by default; sanitize with an allowlist if HTML is required."),
          Rule.new(/\b(system|exec|spawn)\(.*#\{|`[^`]*#\{/, "critical", "command-injection", "Shell command built from interpolated input",
                   "Interpolated shell commands allow command injection.",
                   "Pass arguments as an array: system(\"cmd\", arg1, arg2)."),
          Rule.new(/(api_key|secret|password|token)\s*=\s*["'][^"']{8,}["']/i, "high", "secrets", "Hard-coded credential",
                   "Secrets in source code leak through git history and logs.",
                   "Move it to Rails credentials or an environment variable.")
        ],
        "performance" => [
          Rule.new(/\.all\.(each|map|select)\b/, "medium", "memory", "Loading a whole table into memory",
                   ".all.each instantiates every record at once.",
                   "Use find_each / in_batches, or push the filter into SQL."),
          Rule.new(/\.each do \|(\w+)\|.*\1\.\w+\.(count|where|find|first|last)\b/, "high", "n-plus-one", "Query inside a loop (N+1)",
                   "Each iteration triggers another query.",
                   "Preload with includes/preload or aggregate with a single grouped query."),
          Rule.new(/\.map\(&:id\)/, "low", "query", "map(&:id) on a relation",
                   "Loads full records only to read their ids.",
                   "Use pluck(:id) or ids."),
          Rule.new(/\.where\(.*\)\.first\b/, "low", "query", "where(...).first",
                   "Adds an ORDER BY on the primary key that is usually unnecessary.",
                   "Use find_by(...)."),
          Rule.new(/\bsleep\b/, "medium", "latency", "sleep in application code",
                   "Blocks a Puma thread or job worker.",
                   "Schedule work with set(wait:) on an Active Job instead.")
        ],
        "rails_conventions" => [
          Rule.new(/\brescue Exception\b/, "high", "error-handling", "rescue Exception",
                   "Also swallows SignalException and SystemExit, breaking shutdown.",
                   "Rescue StandardError or a specific error class."),
          Rule.new(/\bupdate_attribute\(/, "medium", "validations", "update_attribute skips validations",
                   "Persists invalid data silently.",
                   "Use update! and handle the validation error."),
          Rule.new(/\bdefault_scope\b/, "medium", "design", "default_scope",
                   "Applies everywhere, including joins and new records; hard to opt out.",
                   "Use an explicit named scope."),
          Rule.new(/\b(binding\.(pry|irb)|debugger|byebug)\b/, "high", "debugging", "Debugger left in code",
                   "Halts the process in production requests.",
                   "Remove the breakpoint."),
          Rule.new(/^\s*puts\b/, "low", "logging", "puts instead of the logger",
                   "Output bypasses Rails.logger levels and tagging.",
                   "Use Rails.logger.info.")
        ],
        "tests" => [
          Rule.new(/\b(xit|xdescribe|skip)\b/, "medium", "coverage", "Disabled test",
                   "Skipped tests silently drop coverage.",
                   "Fix or delete the test, with a tracked reason."),
          Rule.new(/\bsleep\b/, "low", "flakiness", "sleep in a test",
                   "Time-based waits are slow and flaky.",
                   "Use Capybara's waiting matchers or time helpers.")
        ]
      }.freeze

      # Pattern the fake specialist "searches" for before submitting, to exercise the tool loop.
      SEARCH_PATTERNS = {
        "security" => "eval|permit!|html_safe|system|secret",
        "performance" => "\\.all\\.|\\.each|sleep",
        "rails_conventions" => "rescue|update_attribute|default_scope",
        "tests" => "xit|skip|sleep"
      }.freeze

      module_function

      def findings_for(role, diff)
        findings = RULES.fetch(role, []).flat_map do |rule|
          diff.added_lines.filter_map do |added|
            next if role == "tests" && !test_file?(added.file_path)
            next unless rule.pattern.match?(added.text)

            {
              "severity" => rule.severity, "category" => rule.category,
              "file_path" => added.file_path, "line" => added.line,
              "title" => rule.title, "body" => rule.body, "suggestion" => rule.suggestion
            }
          end
        end
        findings + missing_tests(role, diff)
      end

      def missing_tests(role, diff)
        return [] unless role == "tests"

        app_files = diff.paths.select { |p| p.start_with?("app/", "lib/") }
        return [] if app_files.empty? || diff.paths.any? { |p| test_file?(p) }

        [ {
          "severity" => "medium", "category" => "coverage",
          "file_path" => app_files.first, "title" => "Application code changed without tests",
          "body" => "#{app_files.size} application file(s) changed and no spec or test was added or updated.",
          "suggestion" => "Add specs covering the new behaviour."
        } ]
      end

      def test_file?(path) = path.start_with?("spec/", "test/")

      def specialists_for(diff)
        roles = %w[security rails_conventions]
        roles << "performance" if diff.paths.any? { |p| p.end_with?(".rb", ".erb") }
        roles << "tests" if diff.paths.any? { |p| p.start_with?("app/", "lib/", "spec/", "test/") }
        AgentStep::SPECIALIST_ROLES & roles
      end
    end
  end
end
