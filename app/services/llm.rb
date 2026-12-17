# Provider-agnostic LLM layer. Every adapter implements:
#
#   chat(system:, messages:, tools: [], max_tokens: 2048) -> Llm::Response
#
# and raises Llm::Error subclasses; RetryableError subclasses are safe to retry.
module Llm
  PROVIDERS = %w[fake anthropic ollama].freeze

  class Error < StandardError; end
  # A success status with a body we cannot use. The call may have been billed.
  class InvalidResponse < Error; end
  class ConfigurationError < Error; end
  class RetryableError < Error; end
  class RateLimited < RetryableError; end
  class Timeout < RetryableError; end

  # Providers a user may pick. Paid ones appear only once the operator has
  # configured them, so no one can spend on a provider that was never enabled.
  def self.available_providers = PROVIDERS.select { |provider| available?(provider) }

  def self.available?(provider)
    case provider.to_s
    when "fake" then true
    when "anthropic" then Rails.application.credentials.dig(:anthropic, :api_key).present? || ENV["ANTHROPIC_API_KEY"].present?
    when "ollama" then ENV["OLLAMA_URL"].present? || Rails.env.development?
    else false
    end
  end

  # Most tokens one call may generate. Local Ollama thinking models reason
  # before answering and that text counts as output, so they get headroom
  # (a real reviewer turn spent all 2,048 tokens thinking and never called its tool).
  def self.output_ceiling(provider, max_tokens)
    return max_tokens unless provider.to_s == "ollama"

    max_tokens + Integer(ENV.fetch("OLLAMA_THINKING_TOKENS", "8192"), 10)
  end

  def self.client(provider)
    case provider.to_s
    when "fake" then Adapters::Fake.new
    when "anthropic" then Adapters::Anthropic.new
    when "ollama" then Adapters::Ollama.new
    else raise ConfigurationError, "unknown LLM provider: #{provider.inspect}"
    end
  end
end
