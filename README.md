# yxd97.github.io

个人网站和简历。网址：<https://yxd97.github.io>。

- 英文页：`/`。中文页：`/zh/`。切换语言时页面不刷新。
- 两份 PDF 简历（英文、中文）在构建时从同一份数据生成。
- 日常维护只改一个文件：`_data/cv.yml`。

## 1. 改内容

1. 编辑 `_data/cv.yml`。
2. 运行 `rake serve`，在浏览器打开 <http://localhost:4000> 预览。
3. 提交，推送，合并到 `master`。合并后网站自动更新。

不要手改 `assets/cv.pdf` 和 `assets/CV__zh_cn_.pdf`。它们由构建生成，不提交进仓库。

## 2. 数据格式

网站和 PDF 都从 `_data/cv.yml` 生成。文件有 5 块：

```yaml
self: Yixiao Du        # 论文作者里要加粗的名字
profile:  ...          # 姓名、头像、联系方式（网站侧栏 / PDF 抬头）
labels:   ...          # 界面文字：章节标题、「至今」、月份……
sections: ...          # 各章节，按显示顺序排列
footer:   ...          # 网站页脚
```

### 2.1 中英文怎么写

任何文字都可以写成一个值（两种语言共用），也可以写成 `{en: …, zh: …}`（分开写）。

不用翻译的，只写一次：

```yaml
title: ECE Outstanding Ph.D. Teaching Assistant Award
venue: ACM Transactions on Reconfigurable Technology and Systems (TRETS)
```

要翻译的，写成 `en` 和 `zh`：

```yaml
location: {en: "Bellevue, WA", zh: "美国，华盛顿州，贝尔维尤 (Bellevue)"}
```

长句子分两行写，更好对照：

```yaml
bullets:
  - en: Explored functional simulation of HLS designs interfacing with NVMe.
    zh: 初步实现了针对高层次综合 (HLS) 和 NVMe 接口协议的功能性验证
```

规则：

- 只写了 `en`、没写 `zh`：中文页和中文 PDF 显示英文。
- 某种语言下不想显示：把那种语言写成空字符串 `""`。

  ```yaml
  category: {en: "", zh: 专业知识}   # 英文版不显示类别名
  ```

- `en` 必须写。只写 `zh` 会被构建检查报错。
- 列表也可以整体分语言写，例如 `labels.months`。

### 2.2 只在网站显示 / 只在 PDF 显示

默认两边都显示。要只在一边显示，加 `only: web` 或 `only: pdf`。可以加在 3 个地方。

整个章节：

```yaml
- id: services
  only: pdf          # Services 只上 PDF
  items: ...
```

一条条目：

```yaml
- only: pdf          # 这一条技能只上 PDF
  category: {en: "", zh: 专业知识}
  note: ...
```

一个字段：把值包进 `{only: …, value: …}`。

```yaml
advisor: {only: pdf, value: Zhiru Zhang}
tagline: {only: web, value: Ph.D. candidate at Cornell University}
```

`value` 里面照样可以分中英文：

```yaml
location: {only: web, value: {en: "Ithaca, NY, USA", zh: "美国，纽约州，伊萨卡 (Ithaca)"}}
```

列表里的某一项也可以这样包，例如某条要点只上 PDF：

```yaml
bullets:
  - "GPA: 4.04/4.25"
  - {only: pdf, value: "Transferred to MS/Ph.D. program in Aug. 2020"}
```

头像和页脚只有网站用。PDF 不显示它们，不用标。

### 2.3 日期

- 写成 `年-月`，月份两位：`2023-04`。
- 一段时间写成两个日期：`[2025-05, 2025-08]`。
- 到现在还没结束：`[2020-08, present]`。
- 不要写成 `2025-05-01`。YAML 会把它当成日期对象，构建检查会报错。

```yaml
date: 2023-04                 # 获奖、论文：一个日期
date: [2025-05, 2025-08]      # 经历：一段时间
date: [2020-08, present]      # 在读 / 在职
```

显示的样子由 `labels` 决定：

- 英文：`May 2025 – Aug. 2025`、`Aug. 2020 – present`（「至今」的英文写法由 `labels.present` 决定，当前是小写 `present`）
- 中文：`2025/5 – 2025/8`、`2020/8 – 至今`

### 2.4 加粗、斜体、链接

只有 3 种字段支持格式：`bullets`（经历等的要点）、`paragraphs`（About Me 的段落）、`footer`。可用的写法有 3 种：

| 写法 | 效果 |
|---|---|
| `**重要**` | **加粗** |
| `*书名*` | *斜体* |
| `[Prof. Zhiru Zhang](https://www.csl.cornell.edu/~zhiruz/index.html)` | 链接 |

- 不支持 HTML（如 `<a href=…>`）、标题、列表、换行。写了会原样显示。
- 其他字段（标题、作者、地点……）都是纯文字。写 `*` 就显示 `*`。
- 要点要分条：每条写成 `bullets:` 下的一项。不要在一段里用 `-` 分行。

### 2.5 各块的字段

#### `self`

论文作者列表里，和这个名字完全一样的一项自动加粗。数据里不要手写 `**`。

```yaml
self: Yixiao Du
```

#### `profile`（侧栏和 PDF 抬头）

| 字段 | 必填 | 例子 | 说明 |
|---|---|---|---|
| `name` | 是 | `{en: Yixiao Du, zh: Yixiao Du 杜一枭}` | 姓名 |
| `avatar` | | `yixiao.jpg` | 头像，文件放在 `assets/images/`。只有网站用 |
| `tagline` | | `Ph.D. candidate at Cornell University` | 一句话身份 |
| `email` | | | 邮箱 |
| `phone` | | | 电话 |
| `location` | | `{en: "Ithaca, NY, USA", zh: …}` | 所在地，纯文字。PDF 抬头只在没有 `address` 时才显示 `location` |
| `github` | | `yxd97` | 只写用户名 |
| `linkedin` | | `your-id` | 只写 `linkedin.com/in/` 后面那段 |
| `website` | | `"https://yxd97.github.io"` | 个人主页 |
| `address` | | 两行的列表 | 通信地址，每行一项 |

#### `labels`（界面文字）

```yaml
labels:
  sections:                    # 章节标题，每个章节的 id 都要有一条
    education: {en: Education, zh: 教育背景}
    projects: Open-Source Projects
  date: {en: "{month} {year}", zh: "{year}/{month}"}   # 日期的样子
  months:                      # 12 个月的写法
    en: [Jan., Feb., Mar., Apr., May, Jun., Jul., Aug., Sep., Oct., Nov., Dec.]
    zh: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"]
  present: {en: Present, zh: 至今}
  advisor: {en: Advisor, zh: 导师}   # 显示成「导师: Zhiru Zhang」
  mentor: Mentor
  pdf_en: Resume PDF                # 网站上英文 PDF 的链接文字
  pdf_zh: 中文简历                  # 网站上中文 PDF 的链接文字
  switch_lang: {en: 中文, zh: English}   # 语言切换按钮：英文页显示「中文」
```

#### `sections`（章节）

`sections` 是一个列表。列表的顺序就是显示的顺序，网站和 PDF 相同。每个章节有一个 `id`，标题从 `labels.sections` 里按 `id` 取。

| `id` | 内容 | 排版 |
|---|---|---|
| `about` | About Me | 段落 `paragraphs` |
| `education` | 教育背景 | 通用条目 |
| `experience` | 工作经历 | 通用条目 |
| `publications` | 论文 | 论文条目 |
| `awards` | 荣誉奖项 | 通用条目 |
| `services` | 学术服务 | 通用条目 |
| `projects` | 开源项目 | 通用条目 |
| `skills` | 技能 | 技能类别 |

新加一种章节（例如 `teaching`）：起一个新 `id`，在 `labels.sections` 里加标题，条目按「通用条目」写。不用改模板。

About Me：

```yaml
- id: about
  only: web
  paragraphs:
    - 第一段……[Prof. Zhiru Zhang](https://…)……
    - 第二段……
```

通用条目（教育、经历、奖项、服务、项目，以及新加的章节）：

| 字段 | 必填 | 说明 |
|---|---|---|
| `title` | 是 | 学校、公司、奖项、项目名 |
| `subtitle` | | 学位、职位、颁奖单位、项目简介 |
| `link` | | 网址。网站上标题变成链接；PDF 在标题后面显示网址 |
| `date` | | 见 2.3 |
| `location` | | 地点 |
| `advisor` | | 导师名字 |
| `mentor` | | 实习导师名字 |
| `bullets` | | 要点列表，每条一项 |

```yaml
- title: MangoBoost, Inc.
  link: "https://www.mangoboost.io"
  subtitle: Research Intern
  mentor: {only: pdf, value: Eriko Nurvitadhi}
  date: [2023-05, 2023-12]
  location: {en: "Bellevue, WA", zh: "美国，华盛顿州，贝尔维尤 (Bellevue)"}
  bullets:
    - en: Explored functional simulation of HLS designs interfacing with NVMe.
      zh: 初步实现了针对高层次综合 (HLS) 和 NVMe 接口协议的功能性验证
```

论文：

| 字段 | 必填 | 说明 |
|---|---|---|
| `title` | 是 | 论文标题 |
| `authors` | 是 | 作者列表，每人一项 |
| `venue` | 是 | 期刊或会议 |
| `date` | 是 | 发表年月，一个日期 |
| `link` | | DOI 等网址 |
| `award` | | 奖项，如 `Best Paper Award` |

```yaml
- title: "High-Performance Sparse Linear Algebra on HBM-Equipped FPGAs Using HLS: A Case Study on SpMV"
  link: "https://doi.org/10.1145/3490422.3502368"
  authors: [Yixiao Du, Yuwei Hu, Zhongchun Zhou, Zhiru Zhang]
  venue: International Symposium on Field-Programmanle Gate Arrays (FPGA)
  date: 2022-02
```

技能类别：

| 字段 | 必填 | 说明 |
|---|---|---|
| `category` | 是 | 类别名。可以是 `""`（不显示类别名） |
| `skills` | 和 `note` 至少有一个 | 技能列表 |
| `note` | | 一段说明文字。有内容时显示它，不显示 `skills` 列表 |

```yaml
- category: {en: Hardware Description Languages, zh: 硬件描述语言}
  skills: [Verilog, System Verilog]
  note: {only: pdf, value: {en: "", zh: 能熟练使用 Verilog、System Verilog 针对 FPGA 进行 RTL 设计……}}
```

效果：网站两种语言和英文 PDF 显示「类别: Verilog, System Verilog」。中文 PDF 显示「硬件描述语言: 能熟练使用……」。

#### `footer`

网站页脚的一句话，可以有链接。

### 2.6 常做的事

- 加一条经历：在 `experience` 的 `items` 最前面复制一条，改各字段。
- 加一篇论文：在 `publications` 的 `items` 里加一条。`authors` 里照常写自己的名字，会自动加粗。
- 只翻译一部分：只给要翻译的字段写 `{en, zh}`，其他字段不动。
- 调整章节顺序：在 `sections` 里把整个章节剪切到别的位置。
- 某条内容先不上网站：在条目里加 `only: pdf`。

### 2.7 YAML 容易出错的地方

- 值里有 `: `（冒号加空格）、以 `[` `{` `*` `&` `!` `#` 开头、或含 `#` 时，加引号：`"GPA: 3.91/4.00"`、`"Honors & Awards"`。
- `{…}` 写法里，值有英文逗号时加引号：`{en: "Ithaca, NY, USA"}`。
- `yes`、`no`、`on`、`off`、`true`、纯数字要当文字用时，加引号：`"10"`。
- 网址加引号：`"https://…"`。
- 长句可以用 `>-` 折成多行写，换行变成空格：

  ```yaml
  - >-
    Thanks for visiting my website!
    I am an PhD candidate at Cornell ECE, ...
  ```

- 缩进只用空格。

构建时的数据检查会报出错误的位置，例如 `sections[2].items[0].title`。除上面几点外，数据检查还会挡住这些情形：

- 要点、段落写成了非字符串（例如含冒号却没加引号，被 YAML 当成键值对）。
- 应该写成列表的字段（如 `bullets`、`authors`、`skills`）写成了别的类型。

## 3. 本机环境

必需软件：

| 软件 | 用途 | 版本 |
|---|---|---|
| Ruby | Jekyll | 3.4.13（见 `.ruby-version`；Windows 用 RubyInstaller） |
| Bundler | 安装 gem | 4.1.4（见 `Gemfile.lock`） |
| Node.js | 取网站字体（`npm`） | 22.17.0（见 `mise.toml`） |
| Typst | 生成 PDF | 0.15.1（见 `mise.toml`）。Windows 运行 `winget install Typst.Typst`；`Rakefile` 会自动到 winget 安装目录里找。也可以设环境变量 `TYPST` 指向 `typst` 的完整路径 |
| 字体 TeX Gyre Pagella | 英文 PDF 的字体 | Windows 上没装时，`Rakefile` 会到 TeX Live 的 `tex-gyre` 目录里找 |
| 字体 Noto Serif CJK SC | 中文 PDF 的字体 | |
| 可选：WSL | 在 Linux 上构建并和 Windows 的结果对比 | |

WSL 里需要：

- apt 包：`fonts-texgyre`、`fonts-noto-cjk`、`poppler-utils`。
- `mise`（`~/.local/bin/mise`，或在 `PATH` 上）和 `git`。

`scripts/ci-wsl.sh` 用 mise 安装 Ruby（版本取自 `.ruby-version`）、Node.js 和 Typst（版本取自 `mise.toml`）。缓存放在 `~/.cache/yxd97-ci`。

首次使用：

```
git clone https://github.com/yxd97/yxd97.github.io
cd yxd97.github.io
rake setup
```

`rake setup` 做 3 件事，按顺序：

1. 把 git 钩子目录设为 `.githooks`（`git config core.hooksPath .githooks`）。
2. 运行 `npm ci`。
3. 运行 `bundle install`。

首次必须直接运行 `rake setup`。不能写 `bundle exec rake setup`：新环境里 gem 还没装，会报 `Bundler::GemNotFound`。

## 4. 日常命令

| 命令 | 作用 |
|---|---|
| `rake serve` | 依次运行数据检查、`fonts`、`pdf`，再启动本地预览（<http://localhost:4000>）。PDF 只在启动时生成一次。之后改 `_data/cv.yml`，网页会刷新，PDF 不会更新。要更新 PDF，重启 `rake serve` 或运行 `rake pdf` |
| `rake build` | 依次运行数据检查、`fonts`、`pdf`，再用生产模式构建网站到 `_site/` |
| `rake data` | 检查 `_data/cv.yml`（结构、必填字段、日期） |
| `rake test` | 运行数据检查的自测（`scripts/test_check_data.rb`） |
| `rake links` | 检查 `_site/` 里的站内链接、图片和锚点。先运行 `rake build` |
| `rake wsl` | 在 WSL 里再构建一次，和 Windows 的 `_site/` 对比。在 Linux 和 macOS 上打印 skipped |
| `rake check` | 依次运行 `data`、`test`、`build`、`links`、`wsl` |
| `rake pdf` | 只生成两份 PDF |
| `rake fonts` | 先删除 `assets/fonts/`，再从 npm 包复制网站字体进去 |
| `rake setup` | 首次设置，见第 3 节 |

推送前自动检查：`git push` 会触发 `.githooks/pre-push`，它运行 `bundle exec rake check`。检查失败时，推送被拒绝。先修复错误，再推送。`git push --no-verify` 可跳过一次检查。

没有 WSL 时：Windows 上找不到 `wsl`，`rake check` 打印 `ERROR: wsl not found…` 并失败，钩子会挡住推送。变通做法：先运行 `rake build links`，通过后运行 `git push --no-verify`。

不提交这些生成的文件：`assets/fonts/`、`assets/cv.pdf`、`assets/CV__zh_cn_.pdf`、`_site/`、`node_modules/`。

## 5. 部署流程

1. 在分支上改内容，推送，在 GitHub 开 PR 到 `master`。
2. PR 的 CI（GitHub Actions，`.github/workflows/jekyll.yml`）只构建，不部署。构建结果可以在运行页面下载（产物名 `github-pages`）。
3. 检查通过后，合并 PR。
4. 合并到 `master` 后，Actions 自动构建并部署到 GitHub Pages。

CI 的构建步骤：

1. 从 `mise.toml` 读取 Node.js 和 Typst 的版本。
2. 从 GitHub release 下载 Typst，并校验 sha256。改 `mise.toml` 里的 Typst 版本时，必须同步改 workflow 里的 `TYPST_SHA256`，否则构建失败。
3. 用 apt 安装 `fonts-texgyre`、`fonts-noto-cjk`。
4. 依次运行 `rake data test`、`rake build`、`rake links`。

CI 不做 WSL 对比。在 Actions 页面手动运行 workflow 也会部署。

## 6. 文件夹一览

| 路径 | 内容 |
|---|---|
| `_data/cv.yml` | 全部内容。日常只改这个文件 |
| `cv/cv.typ` | PDF 的 Typst 模板 |
| `_plugins/cv_filters.rb` | 唯一的 Jekyll 插件：多语言解析、`only` 过滤、日期、作者加粗、富文本 |
| `_layouts/` | 页面布局 |
| `_includes/` | 页面片段：`head`、`sidebar`、`section`、`footer`、`analytics`、`icon.html`，以及 `icons/*.svg`（9 个 Phosphor 图标） |
| `_sass/` | 样式源文件 |
| `assets/css/` | 样式入口 |
| `assets/js/` | 无刷新切换语言的脚本 |
| `assets/images/` | 头像 `yixiao.jpg` |
| `assets/fonts/` | 网站字体。`rake fonts` 生成，不提交 |
| `assets/cv.pdf`、`assets/CV__zh_cn_.pdf` | 英文、中文 PDF。`rake pdf` 生成，不提交 |
| `index.html`、`zh/index.html` | 英文页（`/`）和中文页（`/zh/`） |
| `favicon.ico` | 网站图标 |
| `Rakefile` | 上面的 `rake` 命令 |
| `mise.toml` | Node.js 和 Typst 的版本（WSL 和 CI 用） |
| `.ruby-version` | Ruby 版本 |
| `Gemfile`、`Gemfile.lock` | Ruby 依赖 |
| `package.json`、`package-lock.json` | 字体的 npm 包 |
| `.gitattributes` | git 属性 |
| `.githooks/` | git 钩子（`pre-push`） |
| `scripts/check_data.rb` | 数据检查 |
| `scripts/test_check_data.rb` | 数据检查的自测 |
| `scripts/check_links.rb` | 站内链接检查 |
| `scripts/ci-wsl.sh` | 在 WSL 里复现 CI 构建并对比 |
| `scripts/stubs/typhoeus.rb` | 链接检查用的 `typhoeus` 替身 |
| `.github/workflows/` | CI 和部署 |
| `_config.yml` | Jekyll 配置 |
| `LICENSE.md` | 原模板作者的许可声明。保留，但不发布到网站 |

`LICENSE.md` 不是 MIT 许可证。它是原模板作者 Xiaoying Riley 的声明：保留页脚的署名链接时可免费使用；不得单独转售、转授权或再分发模板。`_data/cv.yml` 的 `footer` 里有这个署名链接。删掉它，和这份声明冲突。

## 7. 致谢

本站最初基于 Sharath Kumar 的 Jekyll 主题 [sharu725/online-cv](https://github.com/sharu725/online-cv)。该主题的原设计者是 Xiaoying Riley。主题的许可条件以 `LICENSE.md` 为准（见第 6 节）。样式和模板后来已重写。
