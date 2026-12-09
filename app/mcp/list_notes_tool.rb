class ListNotesTool < MCP::Tool
  description "List your most recent notes"
  input_schema(
    properties: { limit: { type: "integer", description: "Max notes to return (default 10)" } }
  )

  def self.call(limit: 10, server_context:)
    notes = server_context[:user].notes.order(created_at: :desc).limit(limit)
    MCP::Tool::Response.new([ { type: "text", text: notes.to_json(only: %i[id title body]) } ])
  end
end
