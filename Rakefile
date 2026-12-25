# frozen_string_literal: true

# Build tasks for the site. `rake -T` lists them.
#
#   rake setup   first-time setup (git hook, npm packages, gems)
#   rake serve   build fonts and PDFs, then run a local preview server
#   rake check   everything that must pass before a push (the pre-push hook runs it)
#
# Every external command has a time limit (see TIMEOUT); a command that
# hangs is killed and the task fails.

require "fileutils"
require "json"
require "rbconfig"
require "timeout"

$stdout.sync = true
$stderr.sync = true

ROOT = __dir__
WINDOWS = Gem.win_platform?

# Seconds allowed per command.
TIMEOUT = {
  npm: 300,
  bundle: 600,
  git: 60,
  typst: 120,
  jekyll: 600,
  wsl: 3300 # the whole of scripts/ci-wsl.sh; the script limits each of its steps to 600
}.freeze

CV_DATA = File.join(ROOT, "_data", "cv.yml")
CV_TYPST = File.join("cv", "cv.typ")
PDFS = {
  "en" => File.join("assets", "cv.pdf"),
  "zh" => File.join("assets", "CV__zh_cn_.pdf")
}.freeze
PDF_FONTS = ["TeX Gyre Pagella", "Noto Serif CJK SC"].freeze

FONT_DIR = File.join(ROOT, "assets", "fonts")
# family, npm package, weights
WEB_FONTS = [
  ["Inter", "@fontsource/inter", [400, 500, 600, 700]],
  ["Noto Sans SC", "@fontsource/noto-sans-sc", [400, 500, 700]]
].freeze

# ---------------------------------------------------------------- helpers

# Looks for an executable on PATH (with PATHEXT on Windows).
def which(name)
  exts = WINDOWS ? ENV.fetch("PATHEXT", ".EXE;.CMD;.BAT").split(";") : [""]
  ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).each do |dir|
    exts.each do |ext|
      path = File.join(dir, name + ext)
      return path if File.file?(path) && File.executable?(path)
    end
  end
  nil
end

def kill_tree(pid)
  if WINDOWS
    system("taskkill", "/T", "/F", "/PID", pid.to_s, out: File::NULL, err: File::NULL)
  else
    begin
      Process.kill("KILL", -pid)
    rescue Errno::ESRCH, Errno::EPERM
      Process.kill("KILL", pid)
    end
  end
rescue Errno::ESRCH
  nil
end

# Runs a command with a time limit (seconds; nil = no limit, for `serve`).
# Output goes straight to the terminal. Fails the task on a non-zero exit
# status or a timeout; on timeout the whole process tree is killed.
def run!(*cmd, timeout:, env: {})
  puts "==> #{cmd.join(' ')}"
  opts = { chdir: ROOT }
  opts[WINDOWS ? :new_pgroup : :pgroup] = true
  pid = Process.spawn(env, *cmd, **opts)
  deadline = timeout && Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
  status = nil
  begin
    loop do
      _, status = Process.wait2(pid, Process::WNOHANG)
      break if status

      if deadline && Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        kill_tree(pid)
        Process.wait2(pid) rescue nil # rubocop:disable Style/RescueModifier
        abort "ERROR: timed out after #{timeout}s: #{cmd.join(' ')}"
      end
      sleep 0.2
    end
  rescue Interrupt
    kill_tree(pid)
    raise
  end
  abort "ERROR: command failed (exit #{status.exitstatus}): #{cmd.join(' ')}" unless status.success?
end

# Runs a command and returns its output (with a time limit). Returns nil if
# the command fails.
def capture(*cmd, timeout:)
  require "open3"
  out = nil
  Timeout.timeout(timeout) do
    out, status = Open3.capture2e(*cmd, chdir: ROOT)
    return nil unless status.success?
  end
  out
rescue Timeout::Error
  abort "ERROR: timed out after #{timeout}s: #{cmd.join(' ')}"
end

def tool_versions
  File.read(File.join(ROOT, "mise.toml"))[/^typst\s*=\s*"([^"]+)"/, 1]
end

# ---------------------------------------------------------------- Typst

# Path of the typst executable: $TYPST, then PATH, then the winget install
# folder (a terminal opened before the install may not have it on PATH yet).
def typst_exe
  @typst_exe ||= begin
    found = ENV["TYPST"] || which("typst")
    if !found && WINDOWS && ENV["LOCALAPPDATA"]
      pattern = File.join(ENV["LOCALAPPDATA"].tr("\\", "/"), "Microsoft", "WinGet", "Packages", "Typst.Typst_*", "**", "typst.exe")
      found = Dir.glob(pattern).first
    end
    abort <<~MSG unless found && File.file?(found)
      ERROR: typst not found.
        Windows: winget install Typst.Typst   (then open a new terminal)
        Linux:   mise install   (version is in mise.toml)
      Or set the TYPST environment variable to the full path of typst.
    MSG
    found
  end
end

def typst_version_check
  version = capture(typst_exe, "--version", timeout: TIMEOUT[:typst])
  abort "ERROR: could not run #{typst_exe} --version" unless version
  want = tool_versions
  return if want.nil? || version.split[1] == want

  warn "WARNING: typst #{version.split[1]} found, but mise.toml pins #{want}; the PDF may differ from CI."
end

# Directories that may hold TeX Gyre fonts besides the system font folders.
def extra_font_dirs
  dirs = []
  dirs.concat(Dir.glob("C:/texlive/*/texmf-dist/fonts/opentype/public/tex-gyre")) if WINDOWS
  dirs << "/usr/share/texmf/fonts/opentype/public/tex-gyre"
  dirs.select { |d| File.directory?(d) }
end

def installed_font_families(font_args)
  out = capture(typst_exe, "fonts", *font_args, timeout: TIMEOUT[:typst])
  abort "ERROR: `typst fonts` failed" unless out
  out.lines.map(&:strip)
end

# Returns the --font-path arguments that make both PDF fonts available.
# System fonts are used first; TeX Live folders are added only when a font
# is missing there (this is how the Windows machine finds TeX Gyre Pagella
# when it is not installed in Windows).
def pdf_font_args
  @pdf_font_args ||= begin
    args = []
    missing = PDF_FONTS - installed_font_families(args)
    unless missing.empty?
      args = extra_font_dirs.flat_map { |d| ["--font-path", d] }
      missing = PDF_FONTS - installed_font_families(args)
    end
    abort <<~MSG unless missing.empty?
      ERROR: font(s) not found: #{missing.join(', ')}
        Linux:   sudo apt install fonts-texgyre fonts-noto-cjk
        Windows: install TeX Gyre Pagella (TeX Live: texmf-dist/fonts/opentype/public/tex-gyre)
                 and Noto Serif CJK SC, or point TYPST_FONT_PATHS at their folders.
    MSG
    args
  end
end

# Reproducible PDFs: the creation date is the time of the last commit.
def source_date_epoch
  return ENV["SOURCE_DATE_EPOCH"] if ENV["SOURCE_DATE_EPOCH"]

  out = capture("git", "log", "-1", "--format=%ct", timeout: TIMEOUT[:git])
  abort "ERROR: cannot read the last commit time (git log failed); set SOURCE_DATE_EPOCH" unless out&.strip&.match?(/\A\d+\z/)
  out.strip
end

# ---------------------------------------------------------------- tasks

desc "First-time setup: git hook, npm packages, gems"
task :setup do
  run! "git", "config", "core.hooksPath", ".githooks", timeout: TIMEOUT[:git]
  run! which("npm") || "npm", "ci", timeout: TIMEOUT[:npm]
  run! "bundle", "install", timeout: TIMEOUT[:bundle]
end

desc "Check _data/cv.yml (structure, required fields, dates)"
task :data do
  load File.join(ROOT, "scripts", "check_data.rb")
  abort "ERROR: data check failed" unless CvCheck.main([CV_DATA]).zero?
end

desc "Self-test of the data check"
task :test do
  run! RbConfig.ruby, File.join("scripts", "test_check_data.rb"), timeout: 60
end

desc "Copy web fonts from node_modules to assets/fonts (not committed)"
task :fonts do
  FileUtils.rm_rf(FONT_DIR)
  count = 0
  WEB_FONTS.each do |family, pkg, weights|
    pkg_dir = File.join(ROOT, "node_modules", pkg)
    abort "ERROR: #{pkg} is not installed. Run `rake setup` first." unless File.directory?(pkg_dir)

    # assets/fonts/<name>/<weight>.css (the fontsource file, unchanged) and
    # assets/fonts/<name>/files/*.woff2 (all slices of that weight).
    out = File.join(FONT_DIR, File.basename(pkg))
    FileUtils.mkdir_p(File.join(out, "files"))
    weights.each do |w|
      css = File.join(pkg_dir, "#{w}.css")
      FileUtils.cp(css, File.join(out, "#{w}.css"))
      # Chinese slices are named ...-400-normal-4.woff2, so the pattern ends in normal*.woff2.
      Dir.glob(File.join(pkg_dir, "files", "*-#{w}-normal*.woff2")).sort.each do |f|
        FileUtils.cp(f, File.join(out, "files", File.basename(f)))
        count += 1
      end
      File.read(css, encoding: "UTF-8").scan(%r{url\(\./files/([^)]+)\)}).flatten.each do |name|
        abort "ERROR: #{family} #{w}.css refers to #{name}, which was not copied" unless File.file?(File.join(out, "files", name))
      end
    end
    FileUtils.cp(File.join(pkg_dir, "LICENSE"), File.join(out, "LICENSE"))
  end
  puts "fonts: #{count} font files in assets/fonts/{inter,noto-sans-sc}"
end

desc "Compile the CV PDFs with Typst (assets/cv.pdf, assets/CV__zh_cn_.pdf)"
task :pdf do
  abort "ERROR: #{CV_TYPST} not found" unless File.file?(File.join(ROOT, CV_TYPST))
  typst_version_check
  font_args = pdf_font_args
  env = { "SOURCE_DATE_EPOCH" => source_date_epoch }
  PDFS.each do |lang, out|
    run! typst_exe, "compile", "--root", ".", *font_args, "--input", "lang=#{lang}", CV_TYPST, out,
         timeout: TIMEOUT[:typst], env: env
  end
end

desc "Production build into _site (data check, fonts, PDFs, Jekyll)"
task build: %i[data fonts pdf] do
  args = %w[exec jekyll build]
  args += ["--baseurl", ENV["JEKYLL_BASEURL"]] if ENV["JEKYLL_BASEURL"]
  run! "bundle", *args, timeout: TIMEOUT[:jekyll], env: { "JEKYLL_ENV" => "production" }
end

desc "Preview server with live reload (http://localhost:4000)"
task serve: %i[data fonts pdf] do
  run! "bundle", "exec", "jekyll", "serve", "--livereload", timeout: nil
end

desc "Check internal links, images and anchors in _site (offline)"
task :links do
  abort "ERROR: _site not found. Run `rake build` first." unless File.directory?(File.join(ROOT, "_site"))
  run! "bundle", "exec", "ruby", File.join("scripts", "check_links.rb"), timeout: 400
end

desc "Rebuild on Linux in WSL and compare with the Windows build (_site)"
task :wsl do
  if WINDOWS
    abort "ERROR: wsl not found. Install WSL (see README) or run `rake build links`." unless which("wsl")
    run! "wsl", "bash", "scripts/ci-wsl.sh", timeout: TIMEOUT[:wsl]
  else
    puts "wsl: skipped (not on Windows; the build above already ran on Linux)"
  end
end

desc "Everything required before a push: build, data check, link check, WSL comparison"
task check: %i[data test build links wsl]

task default: :build
