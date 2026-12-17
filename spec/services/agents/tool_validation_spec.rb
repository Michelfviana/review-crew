require "rails_helper"
require_relative "scripted_llm"

RSpec.describe "Tool call validation" do
  let(:review_run) { create(:review_run) }
  let(:submit) { tool_response("submit_findings", { "findings" => [] }, id: "done") }
  let(:report) { tool_response("submit_report", { "kept_finding_ids" => [], "summary" => "none" }, id: "done") }

  def review(llm) = Agents::Specialist.new(review_run, role: "security", llm:).call
  def consolidate(llm) = Agents::Reviewer.new(review_run, llm:).call
  def last_result(llm) = JSON.parse(llm.requests.last.messages.last.content)

  it "does not run a diff tool that was not offered to the role" do
    llm = ScriptedLlm.new(tool_response("read_file_diff", { "file_path" => "app/controllers/reports_controller.rb" }), report)

    consolidate(llm)

    expect(last_result(llm)).to eq("error" => "tool not available: read_file_diff")
  end

  {
    "a missing argument" => {},
    "a wrong type" => { "pattern" => 12 },
    "arguments that are not an object" => "eval"
  }.each do |label, arguments|
    it "answers #{label} with an error result" do
      llm = ScriptedLlm.new(tool_response("search_diff", arguments), submit)

      review(llm)

      expect(last_result(llm)["error"]).to start_with("invalid arguments")
    end
  end

  {
    "no kept_finding_ids" => { "summary" => "ok" },
    "a kept_finding_ids that is not a list" => { "kept_finding_ids" => nil, "summary" => "ok" },
    "a non-integer id" => { "kept_finding_ids" => [ "x" ], "summary" => "ok" },
    "no summary" => { "kept_finding_ids" => [] }
  }.each do |label, arguments|
    it "fails a report with #{label} and keeps the findings untouched" do
      finding = create(:finding, agent_step: create(:agent_step, review_run:), kept: true)
      llm = ScriptedLlm.new(tool_response("submit_report", arguments))

      expect { consolidate(llm) }.to raise_error(Agents::IterationLimit)
      expect(finding.reload.kept).to be(true)
      expect(review_run.agent_steps.find_by!(role: "reviewer")).to be_failed
    end
  end

  it "lets the model correct an invalid terminal call" do
    llm = ScriptedLlm.new(tool_response("submit_report", { "summary" => "ok" }, id: "bad"), report)

    step = consolidate(llm)

    expect(step.output["summary"]).to eq("none")
    expect(llm.requests.last.messages.last).to have_attributes(role: :tool, tool_call_id: "bad")
    expect(last_result(llm)["error"]).to include("kept_finding_ids")
  end

  it "rejects findings that are not a list" do
    llm = ScriptedLlm.new(tool_response("submit_findings", { "findings" => "none" }))

    expect { review(llm) }.to raise_error(Agents::IterationLimit)
  end
end
