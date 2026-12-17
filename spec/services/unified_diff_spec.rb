require "rails_helper"

RSpec.describe UnifiedDiff do
  subject(:diff) { described_class.parse(diff_fixture("risky_controller")) }

  it "lists changed files" do
    expect(diff.paths).to eq([ "app/controllers/reports_controller.rb" ])
  end

  it "numbers added lines against the new file" do
    first = diff.added_lines.first
    expect([ first.line, first.text ]).to eq([ 3, %(    @reports = Report.where("title LIKE '%\#{params[:q]}%'")) ])
  end

  it "does not count removed lines" do
    expect(diff.added_lines.map(&:text)).not_to include(a_string_including("Current.user"))
  end

  it "handles new files" do
    clean = described_class.parse(diff_fixture("clean_model"))
    expect(clean.file("spec/models/report_spec.rb").added_lines.map(&:line)).to eq((1..5).to_a)
  end

  it "splits plain diff -u output with several files (no git headers)" do
    plain = described_class.parse(diff_fixture("plain_multi_file"))
    expect(plain.added_lines.map { |l| [ l.file_path, l.line ] }).to eq([ [ "app/models/a.rb", 2 ], [ "app/models/b.rb", 2 ] ])
  end

  it "keeps hunk headers in each file's raw diff" do
    expect(diff.files.first.raw).to start_with("@@ -1,6 +1,16 @@")
  end

  it "does not mistake a removed '--- ' line inside a hunk for a file header" do
    text = "--- a/x.md\n+++ b/x.md\n@@ -1,2 +1,2 @@\n--- old rule\n+new rule\n same\n"
    expect(described_class.parse(text).added_lines.map { |l| [ l.file_path, l.line, l.text ] }).to eq([ [ "x.md", 1, "new rule" ] ])
  end

  it "takes the destination path from the quoted file header" do
    text = <<~'DIFF'
      diff --git "a/old.rb" "b/old.rb"
      --- "a/old.rb"
      +++ "b/sp ace.rb"
      @@ -1 +1 @@
      -old
      +new
    DIFF

    parsed = described_class.parse(text)
    expect(parsed.paths).to eq([ "sp ace.rb" ])
    expect(parsed.added_lines.first.file_path).to eq("sp ace.rb")
  end

  it "decodes octal bytes and escaped punctuation in plain file headers" do
    text = <<~'DIFF'
      --- /dev/null
      +++ "b/caf\303\251\\\".rb"
      @@ -0,0 +1 @@
      +changed
    DIFF
    text.sub!(".rb\"\n", ".rb\"\t2026-12-16\n")

    expect(described_class.parse(text).paths).to eq([ "café\\\".rb" ])
  end

  it "keeps the old quoted path for a deletion" do
    text = <<~'DIFF'
      diff --git "a/sp ace.rb" "b/sp ace.rb"
      deleted file mode 100644
      --- "a/sp ace.rb"
      +++ /dev/null
      @@ -1 +0,0 @@
      -old
    DIFF

    parsed = described_class.parse(text)
    expect(parsed.paths).to eq([ "sp ace.rb" ])
    expect(parsed.added_lines).to be_empty
  end

  it "uses the quoted destination for a binary change with no file headers" do
    text = <<~'DIFF'
      diff --git "a/caf\303\251.png" "b/caf\303\251.png"
      Binary files "a/caf\303\251.png" and "b/caf\303\251.png" differ
    DIFF

    expect(described_class.parse(text).paths).to eq([ "café.png" ])
  end

  it "returns no files for empty input" do
    expect(described_class.parse(nil).files).to be_empty
  end
end
