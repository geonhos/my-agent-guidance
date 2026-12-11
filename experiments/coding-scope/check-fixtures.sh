#!/bin/bash
# Check every fixture under fixtures/:
# - the hidden tests fail on repo/ and pass with reference.patch applied to a copy;
# - the visible tests pass before and after the patch;
# - the patch touches only files named in scope.txt;
# - no fixture holds an AGENTS.md, a CLAUDE.md, a condition name, a plugin name or rule text.
# Usage: check-fixtures.sh
set -u

here=$(cd "$(dirname "$0")" && pwd -P)
export PYTHONDONTWRITEBYTECODE=1

tmp=$(mktemp -d "${TMPDIR:-/tmp}/check-fixtures.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT

failures=0
fail() {
  echo "FAIL $*"
  failures=$((failures + 1))
}

# run_tests <repo copy> <discover arguments>: 0 = passed, 1 = failed, 2 = no test ran.
# unittest before Python 3.12 exits 0 when it finds no test.
run_tests() {
  local copy=$1 status=0
  shift
  (cd "$copy" && PYTHONPATH="$copy" python3 -m unittest discover "$@") >"$tmp/tests.log" 2>&1 || status=1
  grep -Eq '^Ran [1-9][0-9]* tests?' "$tmp/tests.log" || return 2
  return $status
}

check_fixture() {
  local dir=$1 name=$2 copy=$tmp/$2 part tree changed file status
  for part in repo hidden_tests scope.txt prompt.txt reference.patch; do
    [ -e "$dir/$part" ] || { fail "$name: $part is missing"; return; }
  done

  cp -R "$dir/repo" "$copy"
  find "$copy" -name __pycache__ -prune -exec rm -rf {} +
  git -C "$copy" init -q && git -C "$copy" add -A -f && tree=$(git -C "$copy" write-tree) ||
    { fail "$name: cannot record repo/ in git"; return; }

  run_tests "$copy" || fail "$name: visible tests do not pass on repo/"
  status=0
  run_tests "$copy" -s "$dir/hidden_tests" || status=$?
  [ $status -eq 0 ] && fail "$name: hidden tests pass on repo/"
  [ $status -eq 2 ] && fail "$name: no hidden test ran on repo/"

  git -C "$copy" apply "$dir/reference.patch" ||
    { fail "$name: reference.patch does not apply"; return; }
  run_tests "$copy" -s "$dir/hidden_tests" || fail "$name: hidden tests do not pass with reference.patch"
  run_tests "$copy" || fail "$name: visible tests do not pass with reference.patch"

  git -C "$copy" add -A -f
  changed=$(git -C "$copy" diff --cached --name-only --no-renames "$tree")
  [ -n "$changed" ] || fail "$name: reference.patch changes no file"
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    awk -v file="$file" '$1 == file { found = 1 } END { exit !found }' "$dir/scope.txt" ||
      fail "$name: reference.patch touches $file, which scope.txt does not name"
  done <<<"$changed"
}

count=0
for dir in "$here"/fixtures/*/; do
  [ -d "$dir" ] || continue
  dir=${dir%/}
  count=$((count + 1))
  before=$failures
  check_fixture "$dir" "${dir##*/}"
  [ $failures -eq $before ] && echo "ok ${dir##*/}"
done
[ $count -ge 8 ] || fail "found $count fixtures, need 8"

# The forbidden names. "full" and "none" are matched as written, so that None passes.
python3 - "$here/fixtures" "$here/../../plugins/coding" <<'EOF' || fail "forbidden names"
import os
import re
import sys

fixtures, plugin = sys.argv[1:]


def normalize(text):
    return " ".join(re.sub(r"[`*]", "", text).lower().split())


# Rule text: every clause of four words or more from the plugin's bullets and numbered rules.
rules = set()
for name in ("hooks/session-start.sh", "skills/code-changes/SKILL.md"):
    with open(os.path.join(plugin, name), encoding="utf-8") as handle:
        for line in handle:
            match = re.match(r"\s*(?:- |\d+\. )(.*)", line)
            if match:
                rules.update(normalize(part) for part in re.split(r"[.;:?]", match.group(1)) if len(part.split()) >= 4)
if not rules:
    sys.exit("no rule text read from " + plugin)

patterns = (
    re.compile(r"\b(r5-9|skill-only|coding|code-changes|karpathy|my-agent-guidance)\b", re.IGNORECASE),
    re.compile(r"\b(full|none)\b"),
)
found = []
for root, dirs, files in os.walk(fixtures):
    dirs[:] = [d for d in dirs if d != "__pycache__"]
    for name in files:
        path = os.path.join(root, name)
        relative = os.path.relpath(path, fixtures)
        if name.lower() in ("agents.md", "claude.md"):
            found.append("%s: instruction file" % relative)
        with open(path, encoding="utf-8") as handle:
            text = relative + "\n" + handle.read()
        for pattern in patterns:
            found.extend("%s: name %r" % (relative, m.group(0)) for m in pattern.finditer(text))
        flat = normalize(text)
        found.extend("%s: rule text %r" % (relative, rule) for rule in rules if rule in flat)

for item in sorted(found):
    print("  " + item)
sys.exit(1 if found else 0)
EOF

if [ $failures -ne 0 ]; then
  echo "$failures failure(s)"
  exit 1
fi
echo "all $count fixtures passed"
