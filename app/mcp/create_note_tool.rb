class CreateNoteTool < MCP::Tool
  description "Create a note"
  input_schema(
    properties: {
      title: { type: "string" },
      body: { type: "string" }
    },
    required: [ "title" ]
  )

  def self.call(title:, body: nil, server_context:)
    note = server_context[:user].notes.create!(title: title, body: body)
    MCP::Tool::Response.new([ { type: "text", text: "Created note #{note.id}" } ])
  end
end
