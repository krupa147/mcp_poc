class McpController < ApplicationController
  include ApiAuthentication

  TOOLS = [ ListNotesTool, FindNoteTool, CreateNoteTool ].freeze

  def handle
    server = MCP::Server.new(
      name: "rails_mcp_poc",
      version: "0.2.0",
      tools: TOOLS,
      server_context: { user: current_user }
    )

    result = server.handle_json(request.raw_post)
    # JSON-RPC notifications have no response body
    return head(:accepted) if result.nil?

    render json: result
  end

  private

  def usage_endpoint
    "mcp"
  end

  # "tools/call:list_notes_tool", "tools/list", "initialize", ...
  def usage_operation
    payload = JSON.parse(request.raw_post)
    return "batch" if payload.is_a?(Array)

    method = payload["method"].to_s
    tool = payload.dig("params", "name") if method == "tools/call"
    tool ? "#{method}:#{tool}" : method.presence
  rescue JSON::ParserError
    "invalid_json"
  end

  def auth_realm
    "mcp"
  end
end
