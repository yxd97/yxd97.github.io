source "https://rubygems.org"

gem "jekyll", "~> 4.4"
gem "webrick", "~> 1.9" # needed by `jekyll serve` on Ruby >= 3.0
gem "bigdecimal" # Liquid 4 requires it; no longer a default gem since Ruby 3.4

# Windows has no zoneinfo database
gem "tzinfo-data", platforms: [:windows, :jruby]

# Link, image and anchor check of the built site (`rake links`)
gem "html-proofer", "~> 5.2"
