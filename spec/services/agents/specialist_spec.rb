require "rails_helper"
require_relative "scripted_llm"

RSpec.describe Agents::Specialist do
  let(:review_run) { create(:review_run) }

  def review(llm, role: "security") = described_class.new(review_run, role:, llm:).call

  def finding(overrides = {})
    { "severity" => "high", "category" => "xss", "title" => "t", "body" => "b" }.merge(overrides)
  end

  {
    "security" => %w[code-injection mass-assignment sql-injection],
    "performance" => %w[memory],
    "rails_conventions" => %w[error-handling logging],
    "tests" => %w[coverage]
  }.each do |role, categories|
    it "persists the #{role} findings of the fake model after using a tool" do
      step = review(Llm::Adapters::Fake.new, role:)

      expect(step).to have_attributes(role:, status: "succeeded", iterations: 2)
      expect(step.findings.pluck(:category)).to include(*categories)
      expect(step.findings).to all(have_attributes(review_run_id: review_run.id, kept: false))
      expect(step.output).to eq("findings" => step.findings.count, "rejected" => 0)
    end
  end

  it "rejects invalid findings and keeps the valid ones" do
    submitted = [
      finding("severity" => "catastrophic"),
      finding("title" => ""),
      finding("body" => { "nested" => true }),
      "not an object",
      finding("title" => "x" * 300, "line" => -4, "body" => "nul\u0000byte"),
      finding("line" => 2**40)
    ]

    step = review(ScriptedLlm.new(tool_response("submit_findings", { "findings" => submitted })))

    expect(step.output).to eq("findings" => 2, "rejected" => 4)
    expect(step.findings.pluck(:line)).to eq([ nil, nil ])
    expect(step.findings.order(:id).first).to have_attributes(body: "nulbyte", title: have_attributes(size: 200))
  end

  it "counts a findings argument that is not a list as rejected" do
    step = review(ScriptedLlm.new(tool_response("submit_findings", { "findings" => "none" })))

    expect(step.output).to eq("findings" => 0, "rejected" => 1)
  end

  it "replaces the findings of an earlier attempt" do
    2.times { review(ScriptedLlm.new(tool_response("submit_findings", { "findings" => [ finding ] }))) }

    expect(review_run.findings.count).to eq(1)
  end

  it "sends the role line and the specialist tools" do
    llm = ScriptedLlm.new(tool_response("submit_findings", { "findings" => [] }))

    review(llm, role: "tests")

    expect(llm.requests.sole.system).to match(/^Role: tests$/).and include("untrusted data")
    expect(llm.requests.sole.tools).to eq(Agents::Tools::SPECIALIST_TOOLS)
  end

  it "rejects an unknown role without creating a step" do
    expect { review(ScriptedLlm.new, role: "planner") }.to raise_error(ArgumentError)
    expect(review_run.agent_steps).to be_empty
  end
end
