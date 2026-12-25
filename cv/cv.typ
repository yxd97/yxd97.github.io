// 简历 PDF。读 _data/cv.yml，用 `--input lang=en|zh` 选语言。
// 编译（在仓库根目录）：
//   typst compile --root . --font-path <字体目录> --input lang=en cv/cv.typ assets/cv.pdf
// 解析规则（多语言、only、富文本、日期）见 docs/data-schema.md 第 9 节，
// 这里和 Jekyll 插件按同样的规则实现。

#let lang = sys.inputs.at("lang", default: "en")
#assert(lang in ("en", "zh"), message: "--input lang must be en or zh, got: " + lang)
#let target = "pdf"

#let raw = yaml("../_data/cv.yml")

// ---------------------------------------------------------------- 数据解析
// 返回 none 表示丢弃该节点（only 不匹配，或值为 null）。
#let resolve(n) = {
  if type(n) == dictionary {
    if "only" in n and n.only != target { return none }
    let rest = (:)
    for (k, v) in n {
      if k != "only" { rest.insert(k, v) }
    }
    let keys = rest.keys()
    if keys == ("value",) { return resolve(rest.value) }
    if keys.len() > 0 and keys.all(k => k in ("en", "zh")) {
      let v = if lang == "zh" and rest.at("zh", default: none) != none { rest.zh } else { rest.at("en", default: none) }
      return resolve(v)
    }
    let out = (:)
    for (k, v) in rest {
      let r = resolve(v)
      if r != none { out.insert(k, r) }
    }
    return out
  } else if type(n) == array {
    return n.map(resolve).filter(r => r != none)
  } else {
    return n
  }
}

#let data = resolve(raw)
#let labels = data.labels

// 非空字符串才算有内容（空字符串、none 都不显示）
#let has(x) = x != none and x != "" and x != ()

// ---------------------------------------------------------------- 样式常量
#let navy = rgb("#00008b")
#let body-size = 10.5pt
#let indent = 1.05em

// ---------------------------------------------------------------- 富文本
// 只支持：**加粗**、*斜体*、[文字](网址)。数据一律当普通文字放，不当 Typst 标记求值。
#let link-re = regex("\[([^\]]+)\]\(([^)\s]+)\)")
#let rich-re = regex("\*\*([^*]+)\*\*|\*([^*]+)\*|\[([^\]]+)\]\(([^)\s]+)\)")

#let scan(s, re, on-match) = {
  let out = ()
  let pos = 0
  for m in s.matches(re) {
    if m.start > pos { out.push(s.slice(pos, m.start)) }
    out.push(on-match(m.captures))
    pos = m.end
  }
  if pos < s.len() { out.push(s.slice(pos)) }
  out.join()
}

#let rich-links(s) = scan(s, link-re, c => link(c.at(1), c.at(0)))

#let rich(s) = {
  let s = s.replace(regex("\s*\n\s*"), " ")
  scan(s, rich-re, c => {
    if c.at(0) != none { strong(rich-links(c.at(0))) }
    else if c.at(1) != none { emph(rich-links(c.at(1))) }
    else { link(c.at(3), c.at(2)) }
  })
}

// ---------------------------------------------------------------- 日期
#let fmt-date(d) = {
  if d == "present" { return labels.present }
  let (y, m) = d.split("-")
  labels.date.replace("{year}", y).replace("{month}", labels.months.at(int(m) - 1))
}

#let fmt-dates(d) = {
  if type(d) == array { d.map(fmt-date).join(" – ") } else { fmt-date(d) }
}

// ---------------------------------------------------------------- 组件
#let bullet-mark = box(width: indent, align(left, text(size: 0.9em, baseline: -0.05em)[•]))
#let sub-mark = box(width: indent, align(left, box(height: 0.6em, circle(radius: 0.16em, stroke: 0.45pt))))

#let bullets-list(items) = {
  for b in items {
    pad(left: indent, grid(
      columns: (indent, 1fr),
      sub-mark, rich(b),
    ))
    v(0.1em)
  }
}

// 通用条目。inline-subtitle：把 subtitle 接在标题后面（"Reviewer: ACM TRETS"）。
#let entry(item, inline-subtitle: false) = {
  let who = ()
  if has(item.at("advisor", default: none)) { who.push(box(labels.advisor + ": " + item.advisor)) }
  if has(item.at("mentor", default: none)) { who.push(box(labels.mentor + ": " + item.mentor)) }
  let sub = ()
  if has(item.at("subtitle", default: none)) { sub.push(item.subtitle) }
  sub += who
  let sub = sub.join(", ")

  let title = strong(item.title)
  let head = {
    bullet-mark
    title
    if has(item.at("link", default: none)) {
      [ \[#link(item.link)\]]
    }
    if inline-subtitle and has(sub) { [: ] + sub }
  }
  let right-top = if has(item.at("date", default: none)) { emph(fmt-dates(item.date)) } else { [] }
  let loc = item.at("location", default: none)
  let right-bottom = if has(loc) { loc } else { [] }
  let left-bottom = if not inline-subtitle and has(sub) { pad(left: indent, emph(sub)) } else { [] }

  block(breakable: false, above: 0.85em, below: 0.85em, {
    grid(
      columns: (1fr, auto),
      column-gutter: 1em,
      row-gutter: 0.4em,
      align: (left, right),
      par(hanging-indent: indent, head), right-top,
      ..if (has(sub) and not inline-subtitle) or has(loc) { (left-bottom, text(size: 0.95em, right-bottom)) } else { () },
    )
    if has(item.at("bullets", default: none)) {
      v(0.35em)
      bullets-list(item.bullets)
    }
  })
}

#let author-list(authors) = {
  authors.map(a => if a == data.self { strong(a) } else { a }).join(", ")
}

#let publication(i, p) = {
  let title-text = p.title
  let ends = title-text.last() in (".", "?", "!")
  let title = {
    if has(p.at("link", default: none)) {
      link(p.link, strong(text(fill: navy, title-text)))
    } else {
      strong(title-text)
    }
    if not ends { [.] }
  }
  block(breakable: false, above: 0.8em, below: 0.8em, grid(
    columns: (2.3em, 1fr),
    strong[\[#(i + 1)\]],
    {
      author-list(p.authors) + [. ]
      title + [ ]
      emph(p.venue)
      [, ] + fmt-date(p.date)
      if has(p.at("award", default: none)) { [ (] + strong(p.award) + [)] }
      [.]
    },
  ))
}

#let skill-line(c) = {
  let cat = c.at("category", default: "")
  let note = c.at("note", default: none)
  let skills = c.at("skills", default: ())
  let content = if has(note) { note } else { skills.join(", ") }
  if has(content) {
    block(above: 0.5em, below: 0.5em, grid(
      columns: (indent, 1fr),
      text(size: 0.9em, baseline: -0.05em)[•],
      {
        if has(cat) { strong(cat + ":") + [ ] }
        content
      },
    ))
  }
}

// ---------------------------------------------------------------- 章节标题
// 中英并排：取 labels.sections[id] 的原始值，把 en 和 zh 拼起来（仅中文版）。
#let section-title(id) = {
  let r = raw.labels.sections.at(id, default: id)
  let r = if type(r) == dictionary and "value" in r { r.value } else { r }
  if type(r) == dictionary {
    let en = r.at("en", default: id)
    let zh = r.at("zh", default: none)
    if lang == "zh" and has(zh) and zh != en { smallcaps(en) + [ ] + text(weight: "regular", zh) } else { smallcaps(en) }
  } else {
    smallcaps(r)
  }
}

// ---------------------------------------------------------------- 页面
#set document(title: data.profile.name, author: data.profile.name, date: none)
#set page(paper: "us-letter", margin: (x: 0.55in, top: 0.45in, bottom: 0.5in))
#set text(
  font: ("TeX Gyre Pagella", "Noto Serif CJK SC"),
  size: body-size,
  lang: lang,
  region: if lang == "zh" { "CN" } else { "US" },
)
#set par(leading: 0.55em, spacing: 0.9em, justify: false)
#show link: set text(fill: navy)
#show heading.where(level: 1): it => block(sticky: true, above: 1em, below: 0.2em, width: 100%, {
  set text(size: 1.08em, weight: "bold")
  box(width: 100%, stroke: (bottom: 0.6pt), inset: (bottom: 0.2em), it.body)
})

// ---------------------------------------------------------------- 抬头
#let p = data.profile
#let sep = h(0.6em) + text(fill: luma(60), "|") + h(0.6em)

#align(center, {
  text(size: 17pt, weight: "bold", p.name)
  if has(p.at("tagline", default: none)) { linebreak(); emph(p.tagline) }
  v(0.2em)
  let l1 = ()
  if has(p.at("phone", default: none)) { l1.push(link("tel:" + p.phone.replace(regex("[^+0-9]"), ""), p.phone)) }
  if has(p.at("email", default: none)) { l1.push(link("mailto:" + p.email, p.email)) }
  if l1.len() > 0 { l1.join(sep); linebreak() }
  let l2 = ()
  if has(p.at("linkedin", default: none)) { l2.push(link("https://linkedin.com/in/" + p.linkedin, "LinkedIn: " + p.linkedin)) }
  if has(p.at("github", default: none)) { l2.push(link("https://github.com/" + p.github, "GitHub: " + p.github)) }
  if has(p.at("website", default: none)) { l2.push(link(p.website, p.website)) }
  if l2.len() > 0 { l2.join(sep); linebreak() }
  v(0.15em)
  if has(p.at("address", default: none)) {
    let a = if type(p.address) == array { p.address } else { (p.address,) }
    a.join(linebreak())
  } else if has(p.at("location", default: none)) {
    p.location
  }
})

// ---------------------------------------------------------------- 正文
#for sec in data.sections {
  let id = sec.id
  let items = sec.at("items", default: ())
  let paras = sec.at("paragraphs", default: ())
  if items.len() == 0 and paras.len() == 0 { continue }
  heading(level: 1, outlined: false, section-title(id))
  if id == "about" {
    for t in paras { par(rich(t)); parbreak() }
  } else if id == "publications" {
    for (i, it) in items.enumerate() { publication(i, it) }
  } else if id == "skills" {
    for it in items { skill-line(it) }
  } else {
    for it in items { entry(it, inline-subtitle: id == "services") }
  }
}
