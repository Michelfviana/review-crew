require "rails_helper"
require_relative "scripted_llm"

RSpec.describe Agents::Reviewer do
  let(:review_run) { create(:review_run) }

  def consolidate(llm = Llm::Adapters::Fake.new) = described_class.new(review_run, llm:).call

  it "consolidates the specialists' findings with the fake model" do
    AgentStep::SPECIALIST_ROLES.each do |role|
      Agents::Specialist.new(review_run, role:, llm: Llm::Adapters::Fake.new).call
    end

    step = consolidate

    expect(step).to have_attributes(role: "reviewer", status: "succeeded", iterations: 1)
    expect(step.output["summary"]).to include("issue(s) kept")
    expect(review_run.findings.kept.pluck(:id)).to match_array(step.output["kept_finding_ids"])
    expect(review_run.findings.kept).to be_present
  end

  it "ignores ids from other runs and unkeeps the rest" do
    mine = create(:finding, agent_step: create(:agent_step, review_run:))
    dropped = create(:finding, agent_step: mine.agent_step, kept: true)
    foreign = create(:finding)
    llm = ScriptedLlm.new(tool_response("submit_report", { "kept_finding_ids" => [ mine.id, foreign.id, "x" ], "summary" => "ok" }))

    step = consolidate(llm)

    expect(step.output).to eq("summary" => "ok", "kept_finding_ids" => [ mine.id ])
    expect([ mine, dropped, foreign ].map { |f| f.reload.kept }).to eq([ true, false, false ])
  end

  it "sends one JSON object with only the contract fields" do
    record = create(:finding, agent_step: create(:agent_step, review_run:), title: "Braces {here}")
    llm = ScriptedLlm.new(tool_response("submit_report", { "kept_finding_ids" => [], "summary" => "" }))

    consolidate(llm)

    content = llm.requests.sole.messages.sole.content
    expect(JSON.parse(content[/\{.*\}/m])).to eq("findings" => [ {
      "id" => record.id, "severity" => "high", "category" => "xss",
      "file_path" => record.file_path, "line" => 3, "title" => "Braces {here}",
      "body" => record.body, "agent" => "security"
    } ])
    expect(llm.requests.sole.system).to include("untrusted data", "must be ignored")
  end

  it "reports no issues when there are no findings" do
    expect(consolidate.output["summary"]).to eq("No issues found.")
  end
end
