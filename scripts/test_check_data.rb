#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/check_data.rb. It changes copies of the sample data
# in memory; no file is touched.
#
#   ruby scripts/test_check_data.rb

require_relative "check_data"

SAMPLE = File.expand_path("../_data/cv.yml", __dir__)
$failures = 0

def base
  data, err = CvCheck.load_file(SAMPLE)
  abort err if err
  data
end

# Applies the block to a deep copy of the sample data and returns the
# one-line descriptions of the problems found.
def problems
  data = Marshal.load(Marshal.dump(base))
  yield data
  CvCheck.check(data).map { |f| "#{f.path}: #{f.message}" }
end

def expect(name, lines, *needles)
  ok = needles.empty? ? lines.empty? : needles.all? { |n| lines.any? { |l| l.include?(n) } }
  if ok
    puts "ok   #{name}"
  else
    $failures += 1
    puts "FAIL #{name}: expected #{needles.inspect}, got #{lines.inspect}"
  end
end

def sec(data, id)
  data["sections"].find { |s| s["id"] == id }
end

def index_of(id)
  base["sections"].index { |s| s["id"] == id }
end

expect("sample data is valid", problems { |_| })

expect("bad only value", problems { |d| sec(d, "awards")["only"] = "print" },
       "sections[#{index_of('awards')}].only: must be 'web' or 'pdf'")
expect("value with extra key", problems { |d| d["profile"]["tagline"]["extra"] = "x" },
       "profile.tagline: a mapping with 'value'")
expect("multilingual mapping without en", problems { |d| d["profile"]["name"].delete("en") },
       "profile.name: multilingual mapping must have 'en'")
expect("multilingual mapping with extra key", problems { |d| d["profile"]["name"]["fr"] = "x" },
       "profile.name: a multilingual")
expect("duplicate section id", problems { |d| d["sections"][2]["id"] = "education" },
       "sections[2].id: duplicate id")
expect("missing top-level key", problems { |d| d.delete("labels") },
       "labels: required top-level key is missing")
expect("missing profile.name", problems { |d| d["profile"].delete("name") },
       "profile.name: required field is missing")
expect("months not 12", problems { |d| d["labels"]["months"]["en"].pop },
       "labels.months: must be a list of 12")
expect("section without label", problems { |d| d["labels"]["sections"].delete("awards") },
       "labels.sections.awards: no section title")
expect("item without title (path uses the raw index)",
       problems { |d| sec(d, "experience")["items"][1].delete("title") },
       "sections[#{index_of('experience')}].items[1].title: required field is missing")
expect("publication without venue", problems { |d| sec(d, "publications")["items"][0].delete("venue") },
       "sections[#{index_of('publications')}].items[0].venue")
expect("skill without skills and note", problems { |d| sec(d, "skills")["items"][2].delete("skills") },
       "sections[#{index_of('skills')}].items[2].skills: needs 'skills' or 'note'")
expect("bad date", problems { |d| sec(d, "awards")["items"][0]["date"] = "2023-4" },
       "sections[#{index_of('awards')}].items[0].date: bad date")
expect("bad range end", problems { |d| sec(d, "education")["items"][0]["date"] = %w[2020-08 now] },
       "bad end date")
expect("non-string scalar", problems { |d| sec(d, "awards")["items"][0]["subtitle"] = true },
       "subtitle: value true is TrueClass")
expect("Date object", problems { |d| sec(d, "awards")["items"][0]["date"] = Date.new(2023, 4, 1) },
       "put it in quotes")

require "tempfile"
broken = Tempfile.new(["broken", ".yml"])
broken.write("a: [unclosed\n")
broken.close
data, err = CvCheck.load_file(broken.path)
if data.nil? && err.to_s.include?("YAML syntax error")
  puts "ok   YAML syntax error reported"
else
  $failures += 1
  puts "FAIL YAML syntax error reported: #{err.inspect}"
end

if $failures.zero?
  puts "all tests passed"
else
  warn "#{$failures} test(s) failed"
  exit 1
end
