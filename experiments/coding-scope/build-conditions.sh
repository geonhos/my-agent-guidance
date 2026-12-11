#!/bin/bash
# Build the four condition folders of the coding-scope experiment from one pinned commit (issue #25).
# Usage: build-conditions.sh <sha> <out>    <out> is a folder outside the repository.
# The plugin of a condition is <out>/<cond>/plugins/coding. The condition "none" has no plugin.
set -euo pipefail

die() {
  echo "build-conditions: $*" >&2
  exit 1
}

[ $# -eq 2 ] || die "usage: build-conditions.sh <sha> <out>"
root=$(cd "$(dirname "$0")/../.." && pwd -P)
sha=$(git -C "$root" rev-parse --verify --quiet "$1^{commit}") || die "not a commit: $1"
out=$2
python3 -c 'import os, sys
out, root = (os.path.realpath(p) for p in sys.argv[1:])
sys.exit(out == root or out.startswith(root + os.sep))' "$out" "$root" || die "<out> is inside the repository: $out"
for cond in none r5-9 full skill-only; do
  [ ! -e "$out/$cond" ] || die "already exists: $out/$cond"
done

# A pristine copy of the commit, as the reference of the checks.
archive=$(mktemp -d)
trap 'rm -rf "$archive"' EXIT
git -C "$root" archive "$sha" plugins/coding | tar -x -C "$archive"

mkdir -p "$out/none"
for cond in r5-9 full skill-only; do
  mkdir -p "$out/$cond"
  git -C "$root" archive "$sha" plugins/coding | tar -x -C "$out/$cond"
done
rm -rf "$out/skill-only/plugins/coding/hooks"

# r5-9: the heredoc body becomes the header line of the pinned commit and the three bullets for rules 5 to 9.
hook=plugins/coding/hooks/session-start.sh
{
  sed -n "1,/<<'EOF'\$/p" "$archive/$hook"
  sed -n "/<<'EOF'\$/{n;p;}" "$archive/$hook"
  cat <<'EOF'
- No feature, abstraction, option or error handling the task does not need.
- Change only what the request needs: no edits to unrelated code, comments or formatting; match the existing style. Every changed line traces to the request.
- Remove what your change made unused.
EOF
  sed -n '/^EOF$/,$p' "$archive/$hook"
} >"$out/r5-9/$hook"

failures=0
fail() {
  echo "FAIL $1" >&2
  failures=$((failures + 1))
}

hook_length() {
  /bin/bash "$1" </dev/null | python3 -c 'import json, sys
output = json.loads(sys.stdin.buffer.read().decode("utf-8"))["hookSpecificOutput"]
print(len(output["additionalContext"]))'
}

full_length=$(hook_length "$out/full/$hook") || fail "full: hook output is not valid JSON"
short_length=$(hook_length "$out/r5-9/$hook") || fail "r5-9: hook output is not valid JSON"
echo "commit $sha"
echo "hook length none: no plugin"
echo "hook length r5-9: $short_length"
echo "hook length full: $full_length"
echo "hook length skill-only: no hook"

# The plan states 850 and 559 for the text after PR #29, and 857 and 566 for 8afc91e.
case "$full_length $short_length" in
  "850 559" | "857 566") ;;
  *) fail "hook lengths (full $full_length, r5-9 $short_length) are not the planned 850 and 559, or 857 and 566" ;;
esac

skill=plugins/coding/skills/code-changes/SKILL.md
diff -r "$archive/plugins/coding" "$out/full/plugins/coding" >/dev/null || fail "full: differs from the archive"
cmp -s "$archive/$skill" "$out/r5-9/$skill" || fail "r5-9: SKILL.md differs from the archive"
cmp -s "$archive/$skill" "$out/skill-only/$skill" || fail "skill-only: SKILL.md differs from the archive"
[ ! -e "$out/skill-only/plugins/coding/hooks" ] || fail "skill-only: hooks/ exists"

[ "$failures" -eq 0 ] || die "$failures check(s) failed"
echo "$sha" >"$out/commit"
echo "all checks passed: $out"
