# Minimal unified-diff parser: which lines were added, and where.
class UnifiedDiff
  AddedLine = Data.define(:file_path, :line, :text)
  FileDiff = Data.define(:path, :added_lines, :raw)

  HUNK_HEADER = /\A@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/
  GIT_DESTINATION = %r{\Adiff --git (?:"(?:[^"\\]|\\.)*"|[^"].*?) ("b/(?:[^"\\]|\\.)*"|b/.+)\z}
  QUOTED_PATH = /\A"((?:[^"\\]|\\(?:[0-3][0-7]{2}|[abfnrtv"\\]))*)"\z/
  PATH_ESCAPES = {
    "a" => "\a", "b" => "\b", "f" => "\f", "n" => "\n", "r" => "\r",
    "t" => "\t", "v" => "\v", '"' => '"', "\\" => "\\"
  }.freeze

  def self.parse(text) = new(text)

  attr_reader :files

  def initialize(text)
    @files = parse(text.to_s)
  end

  def added_lines = files.flat_map(&:added_lines)

  def file(path) = files.find { |f| f.path == path }

  def paths = files.map(&:path)

  private

  # Hunk bodies are consumed by the line counts in their "@@" header, so a
  # removed line that starts with "---" is never mistaken for a file header.
  def parse(text)
    files = []
    current = nil
    git_header = false # "diff --git" already opened the file that "+++" names
    old_path = nil
    new_line = old_left = new_left = 0

    text.each_line(chomp: true) do |row|
      if old_left.positive? || new_left.positive?
        case row[0]
        when "+"
          current[:added] << AddedLine.new(current[:path], new_line, row[1..]) if current[:path]
          new_line += 1
          new_left -= 1
        when "-"
          old_left -= 1
        when " ", nil
          new_line += 1
          new_left -= 1
          old_left -= 1
        end
        current[:raw] << row unless row.start_with?("\\")
      elsif row.start_with?("diff --git ")
        current = start_file(files, decode_path(row[GIT_DESTINATION, 1], "b/"))
        git_header = true
        old_path = nil
      elsif row.start_with?("--- ")
        old_path = decode_path(row.delete_prefix("--- ").split("\t", 2).first, "a/")
      elsif row.start_with?("+++ ")
        path = decode_path(row.delete_prefix("+++ ").split("\t", 2).first, "b/") || old_path
        if git_header
          current[:path] = path if path
        else
          current = start_file(files, path)
        end
        git_header = false
        old_path = nil
      elsif git_header && (destination = row[/\A(?:rename|copy) to (.+)\z/, 1])
        current[:path] = decode_path(destination)
      elsif current && (match = HUNK_HEADER.match(row))
        old_left = match[2] ? match[2].to_i : 1
        new_line = match[3].to_i
        new_left = match[4] ? match[4].to_i : 1
        current[:raw] << row
      end
    end

    files.filter_map { |f| FileDiff.new(f[:path], f[:added], f[:raw].join("\n")) if f[:path] }
  end

  def decode_path(path, prefix = "")
    return if path.nil? || path.empty? || path == "/dev/null"

    if path.start_with?('"')
      quoted = path[QUOTED_PATH, 1]
      return unless quoted

      # Git's octal escapes represent bytes, including each byte of a UTF-8 character.
      path = quoted.b.gsub(/\\([0-3][0-7]{2}|[abfnrtv"\\])/) do
        escape = Regexp.last_match(1)
        PATH_ESCAPES.fetch(escape) { escape.to_i(8).chr(Encoding::BINARY) }
      end.force_encoding(Encoding::UTF_8).scrub
    end

    path = path.delete_prefix(prefix)
    path unless path.empty? || path.include?("\0")
  end

  def start_file(files, path)
    { path:, added: [], raw: [] }.tap { |f| files << f }
  end
end
