module Agents
  # Checks model-supplied tool arguments against the subset of JSON Schema used
  # in Agents::Tools.
  module Arguments
    TYPES = { "object" => Hash, "array" => Array, "string" => String, "integer" => Integer }.freeze

    module_function

    # The first problem found, or nil. With lenient_items, enums and the objects
    # inside lists are left for the caller to filter.
    def error(schema, value, lenient_items: false, name: "arguments")
      return "#{name} must be of type #{schema["type"]}" unless value.is_a?(TYPES.fetch(schema["type"]))
      return "#{name} is not an allowed value" if !lenient_items && schema["enum"]&.exclude?(value)

      case value
      when Hash then object_error(schema, value, lenient_items:)
      when Array then array_error(schema, value, lenient_items:, name:)
      end
    end

    def object_error(schema, value, lenient_items:)
      missing = Array(schema["required"]) - value.keys
      return "missing #{missing.join(", ")}" if missing.any?

      schema.fetch("properties", {}).slice(*value.keys).filter_map do |key, property|
        error(property, value[key], lenient_items:, name: key)
      end.first
    end

    def array_error(schema, value, lenient_items:, name:)
      return "#{name} needs at least #{schema["minItems"]} item(s)" if value.size < schema.fetch("minItems", 0)

      items = schema["items"]
      return if items.nil? || (lenient_items && items["type"] == "object")

      value.filter_map { |item| error(items, item, lenient_items:, name: "#{name} item") }.first
    end
  end
end
