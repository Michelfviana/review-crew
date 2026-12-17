require "rails_helper"

RSpec.describe Finding do
  it "ranks by severity, most severe first" do
    step = create(:agent_step)
    low = create(:finding, agent_step: step, severity: "low")
    critical = create(:finding, agent_step: step, severity: "critical")
    medium = create(:finding, agent_step: step, severity: "medium")
    expect(described_class.ranked).to eq([ critical, medium, low ])
  end

  it "rejects unknown severities" do
    expect(build(:finding, severity: "catastrophic")).not_to be_valid
  end

  it "formats its location" do
    expect(build(:finding, file_path: "a.rb", line: 4).location).to eq("a.rb:4")
  end
end
