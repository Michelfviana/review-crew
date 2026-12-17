module Llm
  # role: :user, :assistant or :tool. Tool results carry tool_call_id.
  Message = Data.define(:role, :content, :tool_calls, :tool_call_id) do
    def initialize(role:, content: nil, tool_calls: [], tool_call_id: nil)
      super(role: role.to_sym, content:, tool_calls:, tool_call_id:)
    end
  end
end
