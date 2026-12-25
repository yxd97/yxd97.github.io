#!/usr/bin/env bash
# Reproduce the CI build job on Linux (WSL) before pushing.
#
# Run from Windows:  wsl scripts/ci-wsl.sh
# Run inside WSL:    scripts/ci-wsl.sh
#
# It snapshots the working tree (uncommitted and untracked files included,
# .gitignore'd files excluded) into a git tree object using a temporary
# index, and exports it with `git archive`. The files therefore have the
# same content, line endings included, as an actions/checkout on Linux;
# your real index and working tree are not touched. It then installs gems
# the way ruby/setup-ruby does (frozen lockfile, Bundler version from
# Gemfile.lock), installs node and typst from mise.toml with mise, runs
# `rake build links` (data check, fonts, PDFs, production Jekyll build, link
# check), and compares the result with the Windows build in ./_site if one
# exists. HTML, CSS and font files must be identical byte for byte. PDFs only
# need to have the same page count and the same text (pdftotext), because the
# font files on the two systems may differ in version.
#
# Needs in WSL: mise (~/.local/bin/mise), pdfinfo and pdftotext (poppler-utils),
# and the fonts of the PDF (apt install fonts-texgyre fonts-noto-cjk).
#
# Environment:
#   CI_WSL_DIR    work directory (default: ~/.cache/yxd97-ci)
#   STEP_TIMEOUT  seconds allowed per step (default: 600)

set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${CI_WSL_DIR:-$HOME/.cache/yxd97-ci}"
STEP_TIMEOUT="${STEP_TIMEOUT:-600}"
MISE="$(command -v mise || echo "$HOME/.local/bin/mise")"

step() { printf '\n==> %s\n' "$*"; }
run() { timeout --kill-after=10 "$STEP_TIMEOUT" "$@"; }

step "Snapshot working tree into $WORK/src"
mkdir -p "$WORK"
# Blobs are stored with LF (core.autocrlf=input), as a commit would store
# them; git archive then writes them out as a Linux checkout would.
g() {
  GIT_INDEX_FILE="$WORK/snapshot.index" run git \
    -c safe.directory='*' -c core.autocrlf=input -c core.safecrlf=false -C "$REPO" "$@"
}
g read-tree HEAD
g add --all
TREE="$(g write-tree)"
echo "tree $TREE (HEAD $(g rev-parse --short HEAD))"
rm -rf "$WORK/src"
mkdir -p "$WORK/src"
g archive --format=tar "$TREE" | tar -x -C "$WORK/src"
cd "$WORK/src"

RUBY_VERSION="$(tr -d '[:space:]' < .ruby-version)"
BUNDLER_VERSION="$(awk '/^BUNDLED WITH/ { getline; print $1 }' Gemfile.lock)"
# Tool versions: ruby from .ruby-version, node and typst from mise.toml.
export MISE_YES=1 MISE_TRUSTED_CONFIG_PATHS="$WORK"
rb() { run "$MISE" exec "ruby@$RUBY_VERSION" -- "$@"; }
# `npm ci` gets at most 300 seconds, the same as on Windows.
NPM_TIMEOUT=$(( STEP_TIMEOUT < 300 ? STEP_TIMEOUT : 300 ))

step "Ruby $RUBY_VERSION, Bundler $BUNDLER_VERSION, node and typst from mise.toml"
run "$MISE" --quiet install "ruby@$RUBY_VERSION"
run "$MISE" --quiet install
if ! rb gem list --installed --exact bundler --version "$BUNDLER_VERSION" > /dev/null; then
  rb gem install bundler --version "$BUNDLER_VERSION" --no-document
fi
rb ruby -v
rb node -v
rb typst --version

step "bundle install (frozen lockfile)"
# Gems live outside src/ so they survive the fresh export on every run.
export BUNDLE_FROZEN=true BUNDLE_PATH="$WORK/bundle"
rb bundle "_${BUNDLER_VERSION}_" install --jobs 4

step "npm ci"
NPM_CACHE="$WORK/npm-cache"
timeout --kill-after=10 "$NPM_TIMEOUT" "$MISE" exec "ruby@$RUBY_VERSION" -- npm ci --cache "$NPM_CACHE" --no-audit --no-fund

step "rake build links (data check, fonts, PDFs, production Jekyll build, link check)"
# The snapshot has no .git; the PDF creation time is the time of the last commit.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(g log -1 --format=%ct)}"
rm -rf _site
rb bundle "_${BUNDLER_VERSION}_" exec rake build links

if [ ! -d "$REPO/_site" ]; then
  step "No Windows build in $REPO/_site; skipped comparison"
  step "OK"
  exit 0
fi

step "Compare with Windows build in $REPO/_site"
status=0

# 1. Everything except PDFs: byte for byte.
if diff -r -q --exclude='*.pdf' "$REPO/_site" _site; then
  echo "HTML, CSS, font and other files: identical."
else
  status=1
  echo "Files differ (see above)." >&2
  if diff -r -q --strip-trailing-cr --exclude='*.pdf' "$REPO/_site" _site > /dev/null; then
    echo "Only line endings differ: the Windows working tree has CRLF files." >&2
    echo "Refresh it (commit or stash first): git rm --cached -r -q . && git reset --hard" >&2
  fi
fi

# 2. PDFs: same set of files, same page count, same text.
pdfs_win="$(cd "$REPO/_site" && find . -name '*.pdf' | sort)"
pdfs_lin="$(cd _site && find . -name '*.pdf' | sort)"
if [ "$pdfs_win" != "$pdfs_lin" ]; then
  status=1
  echo "PDF files differ: Windows: [$pdfs_win] Linux: [$pdfs_lin]" >&2
fi
for f in $pdfs_lin; do
  win="$REPO/_site/$f"
  lin="_site/$f"
  [ -f "$win" ] || continue
  # poppler prints harmless "Syntax Error" warnings for Typst PDFs; stderr is dropped.
  pages_win="$(pdfinfo "$win" 2> /dev/null | awk '/^Pages:/ { print $2 }')"
  pages_lin="$(pdfinfo "$lin" 2> /dev/null | awk '/^Pages:/ { print $2 }')"
  if [ -z "$pages_win" ] || [ "$pages_win" != "$pages_lin" ]; then
    status=1
    echo "PDF $f: page count differs or unreadable (Windows ${pages_win:-?}, Linux ${pages_lin:-?})" >&2
    continue
  fi
  if diff -q <(pdftotext -layout "$win" - 2> /dev/null) <(pdftotext -layout "$lin" - 2> /dev/null) > /dev/null; then
    echo "PDF $f: $pages_lin pages, same text."
  else
    status=1
    echo "PDF $f: text differs between Windows and Linux." >&2
    diff <(pdftotext -layout "$win" - 2> /dev/null) <(pdftotext -layout "$lin" - 2> /dev/null) | head -20 >&2 || true
  fi
done

if [ "$status" -ne 0 ]; then
  echo "Linux and Windows builds differ." >&2
  exit 1
fi
echo "Linux and Windows builds match."

step "OK"
