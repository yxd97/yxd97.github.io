# frozen_string_literal: true

require "cgi"

# Liquid filters that turn _data/cv.yml into page content.
# The data format and the rules implemented here are described in the
# README, section "数据格式".
#
#   {% assign cv = site.data.cv | cv_resolve: page.lang, "web" %}
#   {{ item.bullets[0] | cv_rich }}           bold, italic, links; rest escaped
#   {{ item.date | cv_date: cv.labels }}      "May 2025 – Aug. 2025"
#   {{ pub.authors | cv_authors: cv.self }}   escaped, self in <strong>
#   {{ profile.phone | cv_tel }}              "tel:+16072621889"
module CvFilters
  DROP = Object.new.freeze
  LANGS = %w[en zh].freeze

  RICH = /\*\*([^*]+)\*\*|\*([^*]+)\*|\[([^\]]+)\]\(([^)\s]+)\)/
  LINK = /\[([^\]]+)\]\(([^)\s]+)\)/
  DATE = /\A(\d{4})-(0[1-9]|1[0-2])\z/

  # Resolves the whole data tree for one language and one target ("web" or
  # "pdf"): drops nodes whose `only` names the other target, unwraps
  # {value: ...}, picks one language from {en, zh} (zh falls back to en).
  # The template never shows empty strings or empty lists, so the result
  # leaves them out, together with nulls: a field is either there and
  # non-empty, or missing.
  def cv_resolve(data, lang, target)
    lang = lang.to_s
    lang = "en" unless LANGS.include?(lang)
    out = CvFilters.resolve(data, lang, target.to_s)
    out.equal?(DROP) ? nil : out
  end

  # Rich text: **bold**, *italic*, [text](url). Everything else is plain
  # text and gets HTML-escaped. A newline counts as one space.
  def cv_rich(text)
    return "" if text.nil?

    text = text.to_s.gsub(/\r?\n/, " ")
    CvFilters.scan(text, RICH) do |m|
      if m[1] then "<strong>#{CvFilters.links(m[1])}</strong>"
      elsif m[2] then "<em>#{CvFilters.links(m[2])}</em>"
      else CvFilters.link(m[3], m[4])
      end
    end
  end

  # Formats a date ("2025-05") or a range ([start, end], end may be
  # "present") with labels.date, labels.months and labels.present.
  # Returns plain text; escape it in the template.
  def cv_date(date, labels)
    return "" if date.nil?
    return CvFilters.format_date(date, labels) unless date.is_a?(Array)

    from, to = date
    to = to == "present" ? labels["present"].to_s : CvFilters.format_date(to, labels)
    "#{CvFilters.format_date(from, labels)} \u2013 #{to}"
  end

  # Joins an author list with ", ", escaping every name; the name equal to
  # `self_name` is wrapped in <strong>.
  def cv_authors(authors, self_name)
    Array(authors).map do |a|
      name = CGI.escapeHTML(a.to_s)
      a.to_s == self_name.to_s ? "<strong>#{name}</strong>" : name
    end.join(", ")
  end

  # tel: URL for a phone number: keeps only "+" and digits.
  def cv_tel(phone)
    "tel:#{phone.to_s.gsub(/[^+\d]/, "")}"
  end

  class << self
    def resolve(n, lang, target)
      case n
      when Hash
        return DROP if n.key?("only") && n["only"] != target

        rest = n.reject { |k, _| k == "only" }
        return resolve(rest["value"], lang, target) if rest.keys == ["value"]
        if !rest.empty? && (rest.keys - LANGS).empty?
          v = lang == "zh" && !rest["zh"].nil? ? rest["zh"] : rest["en"]
          return resolve(v, lang, target)
        end

        rest.each_with_object({}) do |(k, v), h|
          r = resolve(v, lang, target)
          h[k] = r unless blank?(r)
        end
      when Array
        n.map { |v| resolve(v, lang, target) }.reject { |r| blank?(r) }
      else
        n
      end
    end

    def blank?(r)
      r.equal?(DROP) || r.nil? || r == "" || r == []
    end

    # Replaces each match of `re` with the block's HTML, escapes the rest.
    def scan(text, re)
      out = +""
      pos = 0
      while (m = re.match(text, pos))
        out << CGI.escapeHTML(text[pos...m.begin(0)]) << yield(m)
        pos = m.end(0)
      end
      out << CGI.escapeHTML(text[pos..])
    end

    def links(text)
      scan(text, LINK) { |m| link(m[1], m[2]) }
    end

    def link(label, url)
      %(<a href="#{CGI.escapeHTML(url)}">#{CGI.escapeHTML(label)}</a>)
    end

    def format_date(date, labels)
      m = DATE.match(date.to_s)
      return date.to_s unless m

      month = Array(labels["months"])[m[2].to_i - 1].to_s
      labels["date"].to_s.gsub("{year}") { m[1] }.gsub("{month}") { month }
    end
  end
end

Liquid::Template.register_filter(CvFilters)
