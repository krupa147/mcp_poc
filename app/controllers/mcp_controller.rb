class McpController < ApplicationController
  TOOLS = [ListNotesTool, FindNoteTool, CreateNoteTool].freeze

  before_action :authenticate!

  def handle
    server = MCP::Server.new(
      name: "rails_mcp_poc",
      version: "0.1.0",
      tools: TOOLS,
      server_context: {}
    )

    result = server.handle_json(request.body.read)
    # JSON-RPC notifications have no response body
    return head(:accepted) if result.nil?

    render json: result
  end

  private

  def authenticate!
    expected = ENV["MCP_TOKEN"]
    return if expected.blank? # POC: no token set = open (localhost only!)

    provided = request.authorization.to_s.delete_prefix("Bearer ")
    head :unauthorized unless ActiveSupport::SecurityUtils.secure_compare(provided, expected)
  end
end
