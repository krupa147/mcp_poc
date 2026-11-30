class ListNotesTool < MCP::Tool
  description "List the most recent notes"
  input_schema(
    properties: { limit: { type: "integer", description: "Max notes to return (default 10)" } }
  )

  def self.call(limit: 10, server_context:)
    notes = Note.order(created_at: :desc).limit(limit)
    MCP::Tool::Response.new([{ type: "text", text: notes.to_json(only: %i[id title body]) }])
  end
end
