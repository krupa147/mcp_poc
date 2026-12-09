namespace :mcp do
  desc "Create/rotate an API token for a user: bin/rails 'mcp:token[you@example.com]'"
  task :token, [ :email ] => :environment do |_t, args|
    abort "Usage: bin/rails 'mcp:token[you@example.com]'" if args[:email].blank?

    token = User.generate_token!(args[:email])
    puts "Token for #{args[:email]} (shown once):"
    puts token
  end
end
