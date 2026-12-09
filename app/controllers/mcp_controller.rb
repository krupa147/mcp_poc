class McpController < ApplicationController
  TOOLS = [ ListNotesTool, FindNoteTool, CreateNoteTool ].freeze

  before_action :authenticate!

  def handle
    server = MCP::Server.new(
      name: "rails_mcp_poc",
      version: "0.1.0",
      tools: TOOLS,
      server_context: { user: @current_user }
    )

    result = server.handle_json(request.body.read)
    # JSON-RPC notifications have no response body
    return head(:accepted) if result.nil?

    render json: result
  end

  private

  def authenticate!
    token = request.authorization.to_s.delete_prefix("Bearer ")
    @current_user = User.from_token(token)
    @current_user ||= dev_user if token.blank?
    return if @current_user

    response.set_header("WWW-Authenticate", 'Bearer realm="mcp"')
    render json: { error: "Invalid or missing bearer token" }, status: :unauthorized
  end

  # DEV ONLY: when MCP_DEV_USER is set, requests with no token run as that user.
  # Lets a hosted MCP connector (which can't send a static bearer token) reach the
  # server through a tunnel. Never set this in production.
  def dev_user
    email = ENV["MCP_DEV_USER"]
    return if email.blank?

    User.find_or_create_by!(email: email)
  end
end
