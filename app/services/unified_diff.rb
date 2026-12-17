# Minimal unified-diff parser: which lines were added, and where.
class UnifiedDiff
  AddedLine = Data.define(:file_path, :line, :text)
  FileDiff = Data.define(:path, :added_lines, :raw)

  HUNK_HEADER = /\A@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@/

  def self.parse(text) = new(text)

  attr_reader :files

  def initialize(text)
    @files = parse(text.to_s)
  end

  def added_lines = files.flat_map(&:added_lines)

  def file(path) = files.find { |f| f.path == path }

  def paths = files.map(&:path)

  private

  def parse(text)
    files = []
    current = nil
    new_line = nil

    text.each_line(chomp: true) do |row|
      if row.start_with?("diff --git ")
        current = start_file(files, row[%r{ b/(.+)\z}, 1])
        new_line = nil
      elsif row.start_with?("+++ ")
        path = row.delete_prefix("+++ ").delete_prefix("b/")
        current = start_file(files, path) if current.nil? && path != "/dev/null"
      elsif (match = HUNK_HEADER.match(row))
        new_line = match[1].to_i
      elsif current && new_line
        current[:raw] << row
        if row.start_with?("+")
          current[:added] << AddedLine.new(current[:path], new_line, row[1..])
          new_line += 1
        elsif row.start_with?(" ")
          new_line += 1
        end
      end
    end

    files.map { |f| FileDiff.new(f[:path], f[:added], f[:raw].join("\n")) }
  end

  def start_file(files, path)
    { path:, added: [], raw: [] }.tap { |f| files << f }
  end
end
