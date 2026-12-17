require "rails_helper"
require_relative "scripted_llm"

RSpec.describe "Size limits" do
  let(:review_run) { create(:review_run) }

  def finding(overrides = {}) = { "severity" => "low", "category" => "c", "title" => "t", "body" => "b" }.merge(overrides)

  def review(findings)
    llm = ScriptedLlm.new(tool_response("submit_findings", { "findings" => findings }))
    Agents::Specialist.new(review_run, role: "security", llm:).call
  end

  it "limits the diff in bytes, not characters" do
    run = build(:review_run, diff: "é" * (ReviewRun::MAX_DIFF_BYTES / 2 + 1))

    expect(run).not_to be_valid
    expect(run.errors[:diff].sole).to include("bytes")
  end

  it "keeps the 50 most severe findings of a specialist" do
    step = review(Array.new(60) { finding } + [ finding("severity" => "critical", "title" => "last") ])

    expect(step.findings.count).to eq(50)
    expect(step.findings.pluck(:title)).to include("last")
    expect(step.output).to eq("findings" => 50, "rejected" => 0, "dropped" => 11)
  end

  it "truncates oversized finding text" do
    step = review([ finding("body" => "b" * 100_000, "suggestion" => "s" * 100_000, "category" => "c" * 1_000, "file_path" => "p" * 5_000) ])

    record = step.findings.sole
    expect(record.body.size).to eq(2_000)
    expect(record.suggestion.size).to eq(2_000)
    expect(record.category.size).to eq(100)
    expect(record.file_path.size).to eq(500)
  end

  describe Agents::DiffTools do
    let(:long_line) { "+#{"é" * 1_000}\n" }
    let(:diff) { UnifiedDiff.parse("--- a/big.rb\n+++ b/big.rb\n@@ -0,0 +1,100 @@\n#{long_line * 100}") }

    def run_tool(name, arguments)
      described_class.new(diff).call(Llm::ToolCall.new(id: "1", name:, arguments:))
    end

    {
      "read_file_diff" => { "file_path" => "big.rb" },
      "search_diff" => { "pattern" => "é" }
    }.each do |name, arguments|
      it "bounds the output of #{name}" do
        output = run_tool(name, arguments)

        expect(output.bytesize).to be <= described_class::MAX_OUTPUT_BYTES
        expect(JSON.parse(output)["truncated"]).to be(true)
      end
    end

    it "bounds the file list of an unknown path" do
      headers = Array.new(3_000) { |i| "--- a/#{"d" * 40}#{i}.rb\n+++ b/#{"d" * 40}#{i}.rb\n@@ -0,0 +1 @@\n+x\n" }.join
      tools = described_class.new(UnifiedDiff.parse(headers))

      output = tools.call(Llm::ToolCall.new(id: "1", name: "read_file_diff", arguments: { "file_path" => "no" }))

      expect(output.bytesize).to be <= described_class::MAX_OUTPUT_BYTES
    end
  end
end
