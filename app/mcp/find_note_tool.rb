class FindNoteTool < MCP::Tool
  description "Find one of your notes by id"
  input_schema(
    properties: { id: { type: "integer" } },
    required: [ "id" ]
  )

  def self.call(id:, server_context:)
    note = server_context[:user].notes.find_by(id: id)
    return MCP::Tool::Response.new([ { type: "text", text: "Note #{id} not found" } ], error: true) unless note

    MCP::Tool::Response.new([ { type: "text", text: note.to_json(only: %i[id title body]) } ])
  end
end
