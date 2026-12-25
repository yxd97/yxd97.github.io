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
# Gemfile.lock), runs the production Jekyll build, and compares the result
# with the Windows build in ./_site if one exists.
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
rb() { run "$MISE" exec "ruby@$RUBY_VERSION" -- "$@"; }

step "Ruby $RUBY_VERSION, Bundler $BUNDLER_VERSION"
run "$MISE" --quiet install "ruby@$RUBY_VERSION"
if ! rb gem list --installed --exact bundler --version "$BUNDLER_VERSION" > /dev/null; then
  rb gem install bundler --version "$BUNDLER_VERSION" --no-document
fi
rb ruby -v

step "bundle install (frozen lockfile)"
# Gems live outside src/ so they survive the fresh export on every run.
export BUNDLE_FROZEN=true BUNDLE_PATH="$WORK/bundle"
rb bundle "_${BUNDLER_VERSION}_" install --jobs 4

step "jekyll build (production)"
rm -rf _site
JEKYLL_ENV=production rb bundle "_${BUNDLER_VERSION}_" exec jekyll build

if [ -d "$REPO/_site" ]; then
  step "Compare with Windows build in $REPO/_site"
  if diff -r --strip-trailing-cr -q "$REPO/_site" _site; then
    echo "Linux and Windows builds are identical."
  else
    echo "Linux and Windows builds differ (see above)." >&2
    exit 1
  fi
else
  step "No Windows build in $REPO/_site; skipped comparison"
fi

step "OK"
