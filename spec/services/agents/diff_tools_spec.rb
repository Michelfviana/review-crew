require "rails_helper"

RSpec.describe Agents::DiffTools do
  subject(:tools) { described_class.new(UnifiedDiff.parse(diff)) }

  let(:diff) { diff_fixture("risky_controller") }

  def run(name, arguments)
    JSON.parse(tools.call(Llm::ToolCall.new(id: "1", name:, arguments:)))
  end

  it "returns an error for an invalid regex" do
    expect(run("search_diff", { "pattern" => "(" })["error"]).to start_with("invalid regex")
  end

  it "returns an error for a missing pattern" do
    expect(run("search_diff", {})).to have_key("error")
  end

  it "returns an error when matching times out" do
    stub_const("Agents::DiffTools::SEARCH_TIMEOUT", -1)

    expect(run("search_diff", { "pattern" => "eval" })["error"]).to include("timed out")
  end

  it "searches added lines only" do
    expect(run("search_diff", { "pattern" => "Current\\.user" })["matches"]).to be_empty
  end

  it "reads the diff of one file" do
    result = run("read_file_diff", { "file_path" => "app/controllers/reports_controller.rb" })

    expect(result["diff"]).to include("+    eval(params[:formula])")
  end

  it "lists the files when the path is unknown" do
    expect(run("read_file_diff", { "file_path" => "/etc/passwd" }))
      .to eq("error" => "file not in diff", "files" => [ "app/controllers/reports_controller.rb" ])
  end

  it "rejects an unknown tool" do
    expect(run("shell", {})["error"]).to include("unknown tool")
  end

  context "with many matching lines" do
    let(:diff) { "diff --git a/a.rb b/a.rb\n+++ b/a.rb\n@@ -0,0 +1,60 @@\n#{"+hit #{"x" * 600}\n" * 60}" }

    it "caps the matches and truncates long lines" do
      result = run("search_diff", { "pattern" => "HIT" })

      expect(result["matches"].size).to eq(50)
      expect(result["matches"].first["text"].size).to eq(500)
      expect(result["truncated"]).to be(true)
    end
  end
end
