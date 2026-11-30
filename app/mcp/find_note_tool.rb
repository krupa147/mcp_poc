class FindNoteTool < MCP::Tool
  description "Find a note by id"
  input_schema(
    properties: { id: { type: "integer" } },
    required: ["id"]
  )

  def self.call(id:, server_context:)
    note = Note.find_by(id: id)
    return MCP::Tool::Response.new([{ type: "text", text: "Note #{id} not found" }], is_error: true) unless note

    MCP::Tool::Response.new([{ type: "text", text: note.to_json(only: %i[id title body]) }])
  end
end
