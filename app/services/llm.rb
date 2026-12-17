# Provider-agnostic LLM layer. Every adapter implements:
#
#   chat(system:, messages:, tools: [], max_tokens: 2048) -> Llm::Response
#
# and raises Llm::Error subclasses; RetryableError subclasses are safe to retry.
module Llm
  PROVIDERS = %w[fake anthropic ollama].freeze

  class Error < StandardError; end
  class ConfigurationError < Error; end
  class RetryableError < Error; end
  class RateLimited < RetryableError; end
  class Timeout < RetryableError; end

  def self.client(provider)
    case provider.to_s
    when "fake" then Adapters::Fake.new
    when "anthropic" then Adapters::Anthropic.new
    when "ollama" then Adapters::Ollama.new
    else raise ConfigurationError, "unknown LLM provider: #{provider.inspect}"
    end
  end
end
