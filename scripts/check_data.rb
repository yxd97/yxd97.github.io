#!/usr/bin/env ruby
# frozen_string_literal: true

# Validates _data/cv.yml (rules: docs/data-schema.md, section 9.9).
#
#   ruby scripts/check_data.rb [path/to/cv.yml]
#
# Exit status 0: no errors. 1: errors (each printed with its location).
# Uses only the Ruby standard library, so it runs with or without Bundler.

require "yaml"
require "date"

module CvCheck
  LANGS = %w[en zh].freeze
  TARGETS = %w[web pdf].freeze
  DATE_RE = /\A\d{4}-(0[1-9]|1[0-2])\z/
  DROP = Object.new.freeze

  # One finding: where it is, what is wrong, and for which language/target
  # combinations (nil = in the raw file, independent of the combination).
  Finding = Struct.new(:path, :message, :combos)

  module_function

  # Parses the file. Returns [data, nil] or [nil, error message].
  def load_file(path)
    text = File.read(path, encoding: "UTF-8")
    [YAML.safe_load(text, permitted_classes: [Date, Time], aliases: false, filename: path), nil]
  rescue Errno::ENOENT
    [nil, "#{path}: file not found"]
  rescue Psych::Exception => e
    [nil, "#{path}: YAML syntax error: #{e.message}"]
  end

  # Returns a list of Findings (empty when the data is valid).
  def check(data)
    findings = []
    unless data.is_a?(Hash)
      return [Finding.new("(top level)", "must be a mapping", nil)]
    end

    check_raw(data, "", findings)
    check_section_ids(data, findings)

    LANGS.product(TARGETS).each do |lang, target|
      origin = {}.compare_by_identity
      resolved = resolve(data, lang, target, "", origin)
      next if resolved.equal?(DROP) || !resolved.is_a?(Hash)

      add = lambda do |path, msg|
        findings << Finding.new(path, msg, ["#{lang}/#{target}"])
      end
      check_resolved(resolved, origin, add)
    end
    merge(findings)
  end

  # Same finding in several combinations -> one finding with all combos.
  def merge(findings)
    findings.group_by { |f| [f.path, f.message] }.map do |(path, msg), group|
      combos = group.flat_map { |f| f.combos || [] }.uniq
      Finding.new(path, msg, combos.empty? ? nil : combos)
    end
  end

  def join(path, key)
    key.is_a?(Integer) ? "#{path}[#{key}]" : (path.empty? ? key.to_s : "#{path}.#{key}")
  end

  # ---- checks on the raw data --------------------------------------------

  def check_raw(node, path, out)
    case node
    when Hash
      node.each_key do |k|
        out << Finding.new(join(path, k.inspect), "key must be a string (quote it)", nil) unless k.is_a?(String)
      end
      if node.key?("only") && !TARGETS.include?(node["only"])
        out << Finding.new(join(path, "only"), "must be 'web' or 'pdf', got #{node['only'].inspect}", nil)
      end
      others = node.keys - ["only"]
      if node.key?("value") && others != ["value"]
        out << Finding.new(path_or_top(path), "a mapping with 'value' may only have 'only' besides it, " \
                           "found extra keys: #{(others - ['value']).join(', ')}", nil)
      end
      if (node.keys & LANGS).any?
        extra = others - LANGS
        if extra.any?
          out << Finding.new(path_or_top(path), "a multilingual {en, zh} mapping may only have the keys " \
                             "'en' and 'zh' (and 'only'), found extra keys: #{extra.join(', ')}", nil)
        end
        unless node.key?("en")
          out << Finding.new(path_or_top(path), "multilingual mapping must have 'en'", nil)
        end
      end
      node.each { |k, v| check_raw(v, join(path, k), out) }
    when Array
      node.each_with_index { |v, i| check_raw(v, join(path, i), out) }
    when String, nil
      nil
    else
      out << Finding.new(path_or_top(path),
                         "value #{node.inspect} is #{node.class}, not text; put it in quotes",
                         nil)
    end
  end

  def path_or_top(path)
    path.empty? ? "(top level)" : path
  end

  def check_section_ids(data, out)
    sections = data["sections"]
    return unless sections.is_a?(Array)

    seen = {}
    sections.each_with_index do |s, i|
      id = s.is_a?(Hash) ? s["id"] : nil
      if id.nil?
        out << Finding.new("sections[#{i}].id", "missing", nil)
      elsif seen.key?(id)
        out << Finding.new("sections[#{i}].id", "duplicate id #{id.inspect} (also sections[#{seen[id]}])", nil)
      else
        seen[id] = i
      end
    end
  end

  # ---- resolving (docs/data-schema.md, section 9.2) -----------------------
  # `origin` maps each resolved Hash/Array to its path in the raw data, so
  # errors found after resolving point to the place in cv.yml.

  def resolve(node, lang, target, path, origin)
    case node
    when Hash
      return DROP if node.key?("only") && node["only"] != target

      rest = node.reject { |k, _| k == "only" }
      return resolve(rest["value"], lang, target, join(path, "value"), origin) if rest.keys == ["value"]

      if !rest.empty? && (rest.keys - LANGS).empty?
        key = lang == "zh" && !rest["zh"].nil? ? "zh" : "en"
        return resolve(rest[key], lang, target, join(path, key), origin)
      end

      out = {}
      origin[out] = path
      rest.each do |k, v|
        r = resolve(v, lang, target, join(path, k), origin)
        out[k] = r unless r.equal?(DROP) || r.nil?
      end
      out
    when Array
      out = []
      origin[out] = path
      node.each_with_index do |v, i|
        r = resolve(v, lang, target, join(path, i), origin)
        out << r unless r.equal?(DROP) || r.nil?
      end
      out
    else
      node
    end
  end

  # ---- checks on the resolved data ---------------------------------------

  def check_resolved(data, origin, add)
    where = ->(node, key) { join(origin[node] || "", key) }

    %w[self profile labels sections].each do |k|
      add.call(k, "required top-level key is missing") unless data.key?(k)
    end
    return unless data["profile"].is_a?(Hash) && data["labels"].is_a?(Hash) && data["sections"].is_a?(Array)

    profile = data["profile"]
    labels = data["labels"]
    add.call(where.call(profile, "name"), "required field is missing") unless text?(profile["name"])
    if data.key?("footer") && !data["footer"].is_a?(String)
      add.call("footer", "must be text, got #{data['footer'].class}; put it in quotes")
    end

    add.call(where.call(labels, "date"), "required field is missing") unless text?(labels["date"])
    add.call(where.call(labels, "present"), "required field is missing") unless text?(labels["present"])
    months = labels["months"]
    unless months.is_a?(Array) && months.length == 12
      add.call(where.call(labels, "months"), "must be a list of 12 month names")
    end

    section_labels = labels["sections"].is_a?(Hash) ? labels["sections"] : {}
    data["sections"].each do |section|
      next unless section.is_a?(Hash)

      id = section["id"]
      add.call(where.call(section, "id"), "missing") if id.nil?
      if id && !text?(section_labels[id])
        add.call(where.call(labels, "sections.#{id}"), "no section title for id #{id.inspect}")
      end
      check_section(section, id, where, add)
    end
  end

  def check_section(section, id, where, add)
    if id == "about"
      if section["paragraphs"].is_a?(Array)
        check_rich_list(section, "paragraphs", where, add)
      else
        add.call(where.call(section, "paragraphs"), "required list is missing")
      end
      return
    end

    items = section["items"]
    unless items.is_a?(Array)
      add.call(where.call(section, "items"), "required list is missing")
      return
    end

    items.each do |item|
      unless item.is_a?(Hash)
        add.call(where.call(section, "items"), "every item must be a mapping")
        next
      end
      case id
      when "publications" then check_publication(item, where, add)
      when "skills" then check_skill(item, where, add)
      else
        add.call(where.call(item, "title"), "required field is missing") unless text?(item["title"])
      end
      check_dates(item, where, add, single: id == "publications")
      check_rich_list(item, "bullets", where, add) if item.key?("bullets")
    end
  end

  # A rich-text list (bullets, paragraphs): must be a list of strings.
  def check_rich_list(node, key, where, add)
    list = node[key]
    unless list.is_a?(Array)
      add.call(where.call(node, key), "must be a list (one entry per '- ' line), got #{list.class}")
      return
    end
    list.each_with_index do |entry, i|
      next if entry.is_a?(String)

      add.call(join(where.call(node, key), i),
               "must be text, got #{entry.class}; a 'word: ...' entry is read as a mapping, so put the entry in quotes")
    end
  end

  def check_publication(item, where, add)
    %w[title venue date].each do |f|
      add.call(where.call(item, f), "required field is missing") unless text?(item[f])
    end
    authors = item["authors"]
    unless authors.is_a?(Array) && !authors.empty?
      add.call(where.call(item, "authors"), "required list is missing")
    end
  end

  def check_skill(item, where, add)
    add.call(where.call(item, "category"), "required field is missing (use \"\" for no category name)") unless item["category"].is_a?(String)
    if item.key?("skills") && !item["skills"].is_a?(Array)
      add.call(where.call(item, "skills"), "must be a list, e.g. [Verilog, C++], got #{item['skills'].class}")
    end
    return if item.key?("skills") || item.key?("note")

    add.call(where.call(item, "skills"), "needs 'skills' or 'note'")
  end

  def check_dates(item, where, add, single:)
    return unless item.key?("date")

    d = item["date"]
    path = where.call(item, "date")
    if d.is_a?(String)
      add.call(path, "bad date #{d.inspect}; use YYYY-MM, e.g. 2025-05") unless d.match?(DATE_RE)
    elsif d.is_a?(Array) && !single
      if d.length != 2
        add.call(path, "a date range needs exactly 2 entries [start, end]")
      else
        start, stop = d
        add.call(path, "bad start date #{start.inspect}; use YYYY-MM") unless start.is_a?(String) && start.match?(DATE_RE)
        unless stop.is_a?(String) && (stop == "present" || stop.match?(DATE_RE))
          add.call(path, "bad end date #{stop.inspect}; use YYYY-MM or present")
        end
      end
    else
      add.call(path, single ? "must be a single date YYYY-MM" : "must be a date YYYY-MM or a range [start, end]")
    end
  end

  def text?(value)
    value.is_a?(String) && !value.empty?
  end

  # ---- command line ------------------------------------------------------

  def report(findings, file)
    findings.each do |f|
      combos = f.combos ? " (#{f.combos.join(', ')})" : ""
      warn "#{file}: #{f.path}: #{f.message}#{combos}"
    end
  end

  def main(argv)
    file = argv[0] || File.expand_path("../_data/cv.yml", __dir__)
    data, err = load_file(file)
    if err
      warn err
      return 1
    end
    findings = check(data)
    report(findings, file)
    if findings.empty?
      puts "data check: #{file} OK"
      0
    else
      warn "data check: #{findings.length} problem(s) found"
      1
    end
  end
end

exit(CvCheck.main(ARGV)) if $PROGRAM_NAME == __FILE__
