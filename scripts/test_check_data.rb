#!/usr/bin/env ruby
# frozen_string_literal: true

# Self-test for scripts/check_data.rb. It changes copies of the sample data
# in memory; no file is touched.
#
#   ruby scripts/test_check_data.rb

require_relative "check_data"

# A small valid file with every kind of section. The tests break it one way at a time.
FIXTURE = <<~YAML
  self: Yixiao Du
  profile:
    name: {en: Yixiao Du, zh: Yixiao Du 杜一枭}
    tagline: {only: web, value: Ph.D. candidate}
  labels:
    sections:
      about: About Me
      education: {en: Education, zh: 教育背景}
      publications: Publications
      awards: Awards
      skills: Skills
    date: {en: "{month} {year}", zh: "{year}/{month}"}
    months:
      en: [Jan., Feb., Mar., Apr., May, Jun., Jul., Aug., Sep., Oct., Nov., Dec.]
      zh: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"]
    present: {en: Present, zh: 至今}
  sections:
    - id: about
      only: web
      paragraphs: [Hello]
    - id: education
      items:
        - title: {en: Cornell University, zh: 康奈尔大学}
          date: [2020-08, present]
        - title: UESTC
          date: [2015-09, 2019-06]
    - id: publications
      items:
        - title: A paper
          authors: [Yixiao Du, Someone]
          venue: FPGA
          date: 2022-02
    - id: awards
      items:
        - title: An award
          date: 2023-04
    - id: skills
      items:
        - category: {en: Languages, zh: 语言}
          skills: [Verilog]
        - category: ""
          note: Some text
YAML

$failures = 0

def base
  YAML.safe_load(FIXTURE, permitted_classes: [Date, Time])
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
       "sections[3].only: must be 'web' or 'pdf'")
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
       problems { |d| sec(d, "education")["items"][1].delete("title") },
       "sections[#{index_of("education")}].items[1].title: required field is missing")
expect("publication without venue", problems { |d| sec(d, "publications")["items"][0].delete("venue") },
       "sections[#{index_of('publications')}].items[0].venue")
expect("skill without skills and note", problems { |d| sec(d, "skills")["items"][1].delete("note") },
       "sections[#{index_of('skills')}].items[1].skills: needs 'skills' or 'note'")
expect("bad date", problems { |d| sec(d, "awards")["items"][0]["date"] = "2023-4" },
       "sections[3].items[0].date: bad date")
expect("bad range end", problems { |d| sec(d, "education")["items"][0]["date"] = %w[2020-08 now] },
       "bad end date")
expect("non-string scalar", problems { |d| sec(d, "awards")["items"][0]["subtitle"] = true },
       "subtitle: value true is TrueClass")
expect("Date object", problems { |d| sec(d, "awards")["items"][0]["date"] = Date.new(2023, 4, 1) },
       "put it in quotes")

expect("bullet written as mapping",
       problems { |d| sec(d, "education")["items"][0]["bullets"] = [{ "GPA" => "3.91/4.00" }] },
       "sections[#{index_of('education')}].items[0].bullets[0]: must be text")
expect("bullets written as string",
       problems { |d| sec(d, "education")["items"][0]["bullets"] = "GPA 3.91" },
       "sections[#{index_of('education')}].items[0].bullets: must be a list")
expect("paragraph written as mapping",
       problems { |d| sec(d, "about")["paragraphs"] = [{ "Note" => "x" }] },
       "sections[0].paragraphs[0]: must be text")
expect("skills written as string",
       problems { |d| sec(d, "skills")["items"][0]["skills"] = "Verilog, System Verilog" },
       "sections[#{index_of('skills')}].items[0].skills: must be a list")
expect("footer not text", problems { |d| d["footer"] = { "a" => "b" } },
       "footer: must be text")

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
