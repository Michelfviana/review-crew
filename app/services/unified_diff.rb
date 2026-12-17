# Minimal unified-diff parser: which lines were added, and where.
class UnifiedDiff
  AddedLine = Data.define(:file_path, :line, :text)
  FileDiff = Data.define(:path, :added_lines, :raw)

  HUNK_HEADER = /\A@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/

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
    new_line = old_left = new_left = 0

    text.each_line(chomp: true) do |row|
      if old_left.positive? || new_left.positive?
        case row[0]
        when "+"
          current[:added] << AddedLine.new(current[:path], new_line, row[1..])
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
        current = start_file(files, row[%r{ b/(.+)\z}, 1])
        git_header = true
      elsif row.start_with?("+++ ")
        path = row.delete_prefix("+++ ").sub(/\t.*\z/, "").delete_prefix("b/")
        current = start_file(files, path) unless git_header || path == "/dev/null"
        git_header = false
      elsif current && (match = HUNK_HEADER.match(row))
        old_left = match[2] ? match[2].to_i : 1
        new_line = match[3].to_i
        new_left = match[4] ? match[4].to_i : 1
        current[:raw] << row
      end
    end

    files.map { |f| FileDiff.new(f[:path], f[:added], f[:raw].join("\n")) }
  end

  def start_file(files, path)
    { path:, added: [], raw: [] }.tap { |f| files << f }
  end
end
