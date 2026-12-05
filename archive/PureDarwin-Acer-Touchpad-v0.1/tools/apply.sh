#!/bin/sh
# Run from the desired PureDarwin worktree. No force/reset; no installation.
set -eu
kit=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
root=$(git rev-parse --show-toplevel)
cd "$root"
mode=${1:---check}
case "$mode" in --check|--apply) ;; *) echo 'Usage: apply.sh [--check|--apply]' >&2; exit 2;; esac
if [ -n "$(git status --porcelain)" ]; then echo 'Use a clean disposable worktree; no changes made.' >&2; exit 1; fi
python3 "$kit/tools/check_base.py" "$root"
# Work in a temporary index so check mode verifies both patches sequentially, without touching the checkout.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
GIT_INDEX_FILE="$tmp/index" git read-tree HEAD
for p in "$kit"/patches/*.patch; do
  GIT_INDEX_FILE="$tmp/index" git apply --cached --check "$p"
  GIT_INDEX_FILE="$tmp/index" git apply --cached "$p"
done
printf 'Both patches apply sequentially to the actual checkout.\n'
if [ "$mode" = --apply ]; then
  for p in "$kit"/patches/*.patch; do git apply --index "$p"; done
  git diff --cached --check
  printf 'Patches staged (needed for Nix). Review git diff --cached before building.\n'
fi
