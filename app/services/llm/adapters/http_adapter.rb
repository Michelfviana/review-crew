require "faraday"

module Llm
  module Adapters
    class HttpAdapter
      private

      def post_json(url, path, payload, headers: {}, secret: nil)
        connection = Faraday.new(url:) do |client|
          client.options.open_timeout = 5
          client.options.read_timeout = 120
        end

        response = connection.post(path, JSON.generate(payload), headers.merge("Content-Type" => "application/json"))
        body = parse_json(response.body)
        return body if response.success? && body.is_a?(Hash)
        raise Error, "Provider returned an invalid JSON response" if response.success?

        raise_http_error(response.status, body, secret)
      rescue Faraday::TimeoutError, Faraday::ConnectionFailed
        raise Timeout, "Provider request timed out or could not connect", cause: nil
      rescue Faraday::Error
        raise Error, "Provider request failed", cause: nil
      end

      def parse_json(body)
        JSON.parse(body)
      rescue JSON::ParserError
        nil
      end

      def raise_http_error(status, body, secret)
        error_class = case status
        when 429 then RateLimited
        when 500..599 then RetryableError
        else Error
        end

        detail = body["error"] if body.is_a?(Hash)
        detail = detail["message"] if detail.is_a?(Hash)
        message = detail.is_a?(String) && detail.present? ? detail : "Provider returned HTTP #{status}"
        message = message.gsub(secret) { "[REDACTED]" } if secret
        raise error_class, message
      end
    end
  end
end
