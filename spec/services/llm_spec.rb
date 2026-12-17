require "rails_helper"

RSpec.describe Llm do
  around do |example|
    original = ENV.to_h.slice("ANTHROPIC_API_KEY", "OLLAMA_URL")
    ENV.delete("ANTHROPIC_API_KEY")
    ENV.delete("OLLAMA_URL")
    example.run
  ensure
    original.each { |k, v| ENV[k] = v }
  end

  before { allow(Rails.application.credentials).to receive(:dig).with(:anthropic, :api_key).and_return(nil) }

  it "offers only the fake provider when nothing is configured" do
    expect(described_class.available_providers).to eq([ "fake" ])
  end

  it "enables paid providers once configured" do
    ENV["ANTHROPIC_API_KEY"] = "test-key"
    ENV["OLLAMA_URL"] = "http://gpu-box:11434"
    expect(described_class.available_providers).to eq(described_class::PROVIDERS)
  end

  it "builds a client per provider and rejects unknown ones" do
    expect(described_class.client("fake")).to be_a(Llm::Adapters::Fake)
    expect { described_class.client("gpt") }.to raise_error(Llm::ConfigurationError)
  end

  it "refuses review runs on a provider that is not enabled" do
    run = build(:review_run, llm_provider: "anthropic")
    expect(run).not_to be_valid
    expect(run.errors[:llm_provider]).to include("is not enabled on this server")
  end
end
