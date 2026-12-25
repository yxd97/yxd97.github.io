# frozen_string_literal: true

# Checks internal links, images, scripts and anchors in the built site, offline.
#
#   bundle exec ruby scripts/check_links.rb [site_dir]     (or: rake links)
#
# Exit status 0 when everything resolves, 1 otherwise. Never touches the network.

require "bundler/setup"
require "timeout"

# html-proofer loads typhoeus (an HTTP client on libcurl) but uses it only for
# external URLs, which are disabled here. Windows has no libcurl, so the real
# gem cannot be loaded there; an empty stand-in lets html-proofer load.
$LOAD_PATH.unshift(File.join(__dir__, "stubs"))
require "html-proofer"

site = File.expand_path(ARGV[0] || File.join("..", "_site"), __dir__)
abort "ERROR: #{site} not found. Run `rake build` first." unless File.directory?(site)

options = {
  checks: %w[Links Images Scripts],
  disable_external: true
}

begin
  Timeout.timeout(300) { HTMLProofer.check_directory(site, options).run }
rescue Timeout::Error
  abort "ERROR: link check timed out after 300s"
rescue StandardError => e
  abort "ERROR: link check failed: #{e.message}"
end
puts "link check: #{site} OK"
