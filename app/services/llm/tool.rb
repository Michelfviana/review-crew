module Llm
  # input_schema is a JSON Schema (object) hash with string keys.
  Tool = Data.define(:name, :description, :input_schema)
end
