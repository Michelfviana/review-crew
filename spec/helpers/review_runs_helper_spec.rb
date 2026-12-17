require "rails_helper"

RSpec.describe ReviewRunsHelper, type: :helper do
  describe "#severity_counts" do
    it "counts findings per severity, most severe first, skipping empty ones" do
      findings = %w[low critical high low].map { |severity| build(:finding, severity:) }

      expect(helper.severity_counts(findings)).to eq([ [ "critical", 1 ], [ "high", 1 ], [ "low", 2 ] ])
    end
  end

  describe "#pipeline_progress" do
    let(:run) { build(:review_run, status: "reviewing") }

    def step(status) = build(:agent_step, status:)

    it "is the share of finished steps while the run is going" do
      steps = [ step("succeeded"), step("failed"), step("running"), step("queued") ]

      expect(helper.pipeline_progress(run, steps)).to eq(50)
    end

    it "is empty before the first step and full once the run has ended" do
      expect(helper.pipeline_progress(run, [])).to eq(0)

      run.status = "failed"
      expect(helper.pipeline_progress(run, [ step("running") ])).to eq(100)
    end
  end
end
