require "rails_helper"

RSpec.describe Llm::Adapters::Fake do
  subject(:llm) { described_class.new }

  let(:diff_message) { Llm::Message.new(role: :user, content: "Review this.\n<diff>\n#{diff_fixture('risky_controller')}</diff>") }

  def specialist_turn(role, messages)
    llm.chat(system: "Role: #{role}\nYou review code.", messages:, tools: Agents::Tools::SPECIALIST_TOOLS)
  end

  it "plans specialists from the file types in the diff" do
    response = llm.chat(system: "Plan.", messages: [ diff_message ], tools: [ Agents::Tools::SELECT_SPECIALISTS ])
    expect(response.tool_call("select_specialists").arguments["roles"]).to eq(AgentStep::SPECIALIST_ROLES)
  end

  it "plans and reviews quoted test paths and skips hunks with no usable path" do
    patch = <<~DIFF
      diff --git unresolved
      @@ -0,0 +1 @@
      +skip
      diff --git "a/spec/sp ace_spec.rb" "b/spec/sp ace_spec.rb"
      --- /dev/null
      +++ "b/spec/sp ace_spec.rb"
      @@ -0,0 +1 @@
      +skip
    DIFF
    message = Llm::Message.new(role: :user, content: "<diff>\n#{patch}</diff>")

    plan = llm.chat(system: "Plan.", messages: [ message ], tools: [ Agents::Tools::SELECT_SPECIALISTS ])
    expect(plan.tool_call("select_specialists").arguments["roles"]).to eq(AgentStep::SPECIALIST_ROLES)

    result = Llm::Message.new(role: :tool, content: "[]", tool_call_id: "search")
    review = specialist_turn("tests", [ message, result ])
    findings = review.tool_call("submit_findings").arguments.fetch("findings")
    expect(findings.pluck("file_path")).to eq([ "spec/sp ace_spec.rb" ])
  end

  it "searches the diff before submitting, exercising the tool loop" do
    first = specialist_turn("security", [ diff_message ])
    expect(first.tool_calls.map(&:name)).to eq([ "search_diff" ])

    tool_result = Llm::Message.new(role: :tool, content: "[]", tool_call_id: first.tool_calls.first.id)
    assistant = Llm::Message.new(role: :assistant, tool_calls: first.tool_calls)
    second = specialist_turn("security", [ diff_message, assistant, tool_result ])
    categories = second.tool_call("submit_findings").arguments["findings"].map { |f| f["category"] }

    expect(categories).to include("sql-injection", "mass-assignment", "code-injection")
  end

  it "reports usage" do
    response = specialist_turn("performance", [ diff_message ])
    expect(response.input_tokens).to be_positive
    expect(response.output_tokens).to be_positive
  end

  it "consolidates duplicate findings, keeping the most severe" do
    findings = [
      { "id" => 1, "severity" => "medium", "category" => "x", "file_path" => "a.rb", "line" => 1 },
      { "id" => 2, "severity" => "critical", "category" => "x", "file_path" => "a.rb", "line" => 1 },
      { "id" => 3, "severity" => "info", "category" => "y", "file_path" => "a.rb", "line" => 2 }
    ]
    message = Llm::Message.new(role: :user, content: { findings: }.to_json)
    response = llm.chat(system: "Consolidate.", messages: [ message ], tools: [ Agents::Tools::SUBMIT_REPORT ])

    expect(response.tool_call("submit_report").arguments["kept_finding_ids"]).to eq([ 2 ])
  end

  it "flags missing tests only when app code changes without specs" do
    risky = Llm::Adapters::FakeRules.findings_for("tests", UnifiedDiff.parse(diff_fixture("risky_controller")))
    clean = Llm::Adapters::FakeRules.findings_for("tests", UnifiedDiff.parse(diff_fixture("clean_model")))
    expect(risky.map { |f| f["category"] }).to eq([ "coverage" ])
    expect(clean).to be_empty
  end
end
