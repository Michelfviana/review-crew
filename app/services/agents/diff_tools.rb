module Agents
  # Executes the read-only tools offered to specialists. Every result is a JSON
  # string; bad input is reported to the model as {"error": ...}, not raised.
  class DiffTools
    MAX_MATCHES = 50
    MAX_TEXT = 500
    MAX_PATHS = 50
    MAX_OUTPUT_BYTES = 40_000
    MATCH_TIMEOUT = 0.5 # seconds per line
    SEARCH_TIMEOUT = 2.0 # seconds per search

    def initialize(diff)
      @diff = diff
    end

    def call(tool_call)
      result =
        case tool_call.name
        when Tools::SEARCH_DIFF.name then search(tool_call.arguments["pattern"])
        when Tools::READ_FILE_DIFF.name then read(tool_call.arguments["file_path"])
        else { "error" => "unknown tool: #{tool_call.name.to_s.truncate(100)}" }
        end
      bounded(result)
    end

    private

    attr_reader :diff

    # Drops matches, or cuts the file diff, until the JSON fits.
    def bounded(result)
      json = JSON.generate(result)
      while json.bytesize > MAX_OUTPUT_BYTES
        if result["matches"].present?
          result["matches"].pop
        elsif result["diff"].present?
          result["diff"] = result["diff"].byteslice(0, result["diff"].bytesize / 2).scrub("")
        else
          result = { "error" => "tool output too large" }
        end
        result["truncated"] = true
        json = JSON.generate(result)
      end
      json
    end

    def search(pattern)
      return { "error" => "pattern must be a non-empty string" } unless pattern.is_a?(String) && !pattern.empty?

      regexp = Regexp.new(pattern, Regexp::IGNORECASE, timeout: MATCH_TIMEOUT)
      matches = matching_lines(regexp, limit: MAX_MATCHES + 1)
      {
        "matches" => matches.first(MAX_MATCHES).map { |l| { "file_path" => l.file_path, "line" => l.line, "text" => l.text.truncate(MAX_TEXT) } },
        "truncated" => matches.size > MAX_MATCHES
      }
    rescue Regexp::TimeoutError
      { "error" => "search timed out; use a simpler pattern" }
    rescue RegexpError, ArgumentError, EncodingError => e
      { "error" => "invalid regex: #{e.message.truncate(MAX_TEXT)}" }
    end

    def matching_lines(regexp, limit:)
      deadline = now + SEARCH_TIMEOUT
      diff.added_lines.lazy.select do |line|
        raise Regexp::TimeoutError if now > deadline

        regexp.match?(line.text)
      end.first(limit)
    end

    def read(path)
      file = diff.file(path)
      unless file
        paths = diff.paths.first(MAX_PATHS).map { |name| name.to_s.truncate(200) }
        return { "error" => "file not in diff", "files" => paths }
      end

      { "file_path" => file.path, "diff" => file.raw }
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
