require "rails_helper"
require_relative "scripted_llm"

RSpec.describe Agents::ToolLoop do
  let(:review_run) { create(:review_run) }
  let(:step) { review_run.agent_steps.find_by!(role: "security") }
  let(:submit) { tool_response("submit_findings", { "findings" => [] }, id: "done") }

  def review(llm) = Agents::Specialist.new(review_run, role: "security", llm:).call

  it "appends the assistant turn and the tool results" do
    llm = ScriptedLlm.new(tool_response("search_diff", { "pattern" => "EVAL" }, id: "s1"), submit)

    review(llm)

    assistant, result = llm.requests.last.messages.last(2)
    expect(assistant).to have_attributes(role: :assistant, tool_calls: [ have_attributes(id: "s1") ])
    expect(result).to have_attributes(role: :tool, tool_call_id: "s1")
    expect(JSON.parse(result.content)["matches"]).to contain_exactly(
      include("file_path" => "app/controllers/reports_controller.rb", "text" => a_string_including("eval("))
    )
  end

  it "reminds a model that answers in plain text" do
    llm = ScriptedLlm.new(text_response("Looks fine."), submit)

    review(llm)

    expect(llm.requests.last.messages.map(&:role)).to eq(%i[user assistant user])
    expect(llm.requests.last.messages.last.content).to include("submit_findings")
  end

  it "stops after six iterations" do
    llm = ScriptedLlm.new(tool_response("search_diff", { "pattern" => "x" }))

    expect { review(llm) }.to raise_error(Agents::IterationLimit)
    expect(llm.requests.size).to eq(6)
    expect(step).to have_attributes(status: "failed", iterations: 6, error_message: a_string_including("submit_findings"))
  end

  it "does not call the model once the budget is spent" do
    create(:agent_step, review_run:, role: "planner", input_tokens: review_run.token_budget)
    llm = ScriptedLlm.new(submit)

    expect { review(llm) }.to raise_error(Agents::BudgetExceeded)
    expect(llm.requests).to be_empty
    expect(step.status).to eq("failed")
  end

  it "stops mid-loop when the budget runs out" do
    review_run.update!(token_budget: 20_000)
    call = Llm::ToolCall.new(id: "s1", name: "search_diff", arguments: { "pattern" => "x" })
    llm = ScriptedLlm.new(Llm::Response.new(tool_calls: [ call ], input_tokens: 19_000, output_tokens: 5))

    expect { review(llm) }.to raise_error(Agents::BudgetExceeded)
    expect(llm.requests.size).to eq(1)
  end
end
