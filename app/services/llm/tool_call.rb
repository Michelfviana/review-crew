module Llm
  # arguments is a Hash with string keys.
  ToolCall = Data.define(:id, :name, :arguments)
end
