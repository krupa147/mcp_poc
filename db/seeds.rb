user = User.find_or_create_by!(email: "demo@example.com")
user.notes.find_or_create_by!(title: "Welcome") { |n| n.body = "First note from seeds" }
user.notes.find_or_create_by!(title: "MCP POC") { |n| n.body = "Exposed via the mcp gem" }
