Note.find_or_create_by!(title: "Welcome") { |n| n.body = "First note from seeds" }
Note.find_or_create_by!(title: "MCP POC") { |n| n.body = "Exposed via the mcp gem" }
