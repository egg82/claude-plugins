#!/usr/bin/env bash
# Docs checks: dangling
# [[wikilinks]] (they dead-end an installer's agent and leak a private note's name), NO-SHIP markers,
# seeded `type: user` or `check:` memories, repeated headings from a bad graft, and plugin.json /
# marketplace.json drift (all from config-hygiene's hygiene.py, `refs` and `shareable`), and a stale
# cross-reference block in CATALOG.md.
# CI runs this (.github/workflows/ci.yml); run it locally the same way: bash ci/docs-checks.sh
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT" || exit 1
H=plugins/config-care/skills/config-hygiene/hygiene.py
HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
# refs resolves a link against ~/.claude/memory, so give it this repo's stances there: the repo is then
# the only place a link can resolve, which is exactly what an installer has.
mkdir -p "$HOME/.claude/projects" "$HOME/.claude/memory"
cp stances/*/*.md "$HOME/.claude/memory/"
export HOME

mapfile -d '' skill_dirs < <(find plugins -mindepth 2 -maxdepth 2 -type d -name skills -print0 | sort -z)
[ "${#skill_dirs[@]}" -gt 0 ] || { echo "no plugins/*/skills directories found"; exit 1; }

failed=0
for d in "${skill_dirs[@]}"; do
  if ! out=$(python3 "$H" refs --skills "$d" 2>&1); then
    printf 'FAIL  refs %s\n%s\n' "$d" "$(sed 's/^/      | /' <<< "$out")"
    failed=$((failed + 1))
  fi
done
echo "refs: ${#skill_dirs[@]} skill trees checked, $failed with dangling links"

if ! out=$(python3 "$H" shareable --share-root . 2>&1); then
  printf 'FAIL  shareable\n%s\n' "$(sed 's/^/      | /' <<< "$out")"
  failed=$((failed + 1))
else
  echo "shareable: clean"
fi

if ! out=$(python3 -B tools/xref.py --check CATALOG.md 2>&1); then
  printf 'FAIL  xref\n%s\n' "$(sed 's/^/      | /' <<< "$out")"
  failed=$((failed + 1))
else
  echo "xref: CATALOG.md is current"
fi

[ "$failed" -eq 0 ]
