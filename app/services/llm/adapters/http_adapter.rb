require "faraday"

module Llm
  module Adapters
    class HttpAdapter
      private

      def post_json(url, path, payload, headers: {})
        connection = Faraday.new(url:) do |client|
          client.options.open_timeout = 5
          client.options.read_timeout = 120
        end

        response = connection.post(path, JSON.generate(payload), headers.merge("Content-Type" => "application/json"))
        raise_http_error(response.status) unless response.success?

        body = parse_json(response.body)
        return body if body.is_a?(Hash)

        raise InvalidResponse, "Provider returned an invalid JSON response"
      rescue Faraday::TimeoutError, Faraday::ConnectionFailed
        raise Timeout, "Provider request timed out or could not connect", cause: nil
      rescue Faraday::Error
        raise Error, "Provider request failed", cause: nil
      end

      def parse_json(body)
        return unless body.is_a?(String)

        utf8 = body.b.force_encoding(Encoding::UTF_8)
        JSON.parse(utf8) if utf8.valid_encoding?
      rescue JSON::ParserError
        nil
      end

      def raise_http_error(status)
        error_class = case status
        when 429 then RateLimited
        when 500..599 then RetryableError
        else Error
        end

        # Provider errors can echo request data, including credentials and diffs.
        raise error_class, "Provider returned HTTP #{status}", cause: nil
      end

      def response_field(object, key, type, default: nil)
        value = object.fetch(key, default)
        invalid_response! unless value.is_a?(type)
        value
      end

      def token_count(object, key)
        value = response_field(object, key, Integer, default: 0)
        invalid_response! if value.negative?
        value
      end

      def stop_reason(value)
        invalid_response! unless value.nil? || value.is_a?(String)
        value
      end

      def invalid_response!
        raise InvalidResponse, "Provider returned an invalid response", cause: nil
      end
    end
  end
end
