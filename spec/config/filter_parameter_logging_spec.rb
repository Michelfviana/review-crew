require "rails_helper"

RSpec.describe "Parameter filtering" do
  let(:filter) { ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters) }

  # Found on the first dev boot after the merge: Rails also filters hashes with
  # Symbol keys (for example ActiveRecord attributes), and the custom rule
  # called String#include? on them, so every page returned 500.
  it "accepts Symbol keys" do
    expect(filter.filter(title: "Fix", diff: "+secret")).to eq(title: "Fix", diff: "[FILTERED]")
  end

  it "filters a percent-encoded token key" do
    expect(filter.filter("%74oken" => "abc", "page" => "2")).to eq("%74oken" => "[FILTERED]", "page" => "2")
  end
end
