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

  it "returns no files for empty input" do
    expect(described_class.parse(nil).files).to be_empty
  end
end
