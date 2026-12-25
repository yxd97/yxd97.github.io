# frozen_string_literal: true

# Stand-in for the typhoeus gem, used only by `rake links`.
#
# html-proofer requires typhoeus (an HTTP client built on libcurl) when it
# loads, but only uses it for external URLs. `rake links` checks internal
# links only (disable_external: true), and Windows has no libcurl, so the real
# gem cannot even be loaded there. This empty module lets html-proofer load.
module Typhoeus
end
