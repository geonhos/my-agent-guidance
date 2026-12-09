#!/bin/bash
# Run one task under one condition, once, in a fresh copy of the task repository (issue #25).
# Usage: CONDITIONS_DIR=<out of build-conditions.sh> RUNS_DIR=<folder outside the repository> \
#          run.sh [--dry-run] <task> <cond> <n>
# Results go to $RUNS_DIR/<task>-<cond>-<n>/. --dry-run prints the command and runs nothing.
set -euo pipefail

die() {
  echo "run: $*" >&2
  exit 1
}
usage="usage: run.sh [--dry-run] <A1..A8> <none|r5-9|full|skill-only> <n>"

dry=
if [ "${1:-}" = --dry-run ]; then
  dry=1
  shift
fi
[ $# -eq 3 ] || die "$usage"
task=$1 cond=$2 n=$3
case $task in A[1-8]) ;; *) die "$usage" ;; esac
case $cond in none | r5-9 | full | skill-only) ;; *) die "$usage" ;; esac
case $n in '' | *[!0-9]* | 0*) die "$usage" ;; esac
[ -n "${CONDITIONS_DIR:-}" ] && [ -n "${RUNS_DIR:-}" ] || die "set CONDITIONS_DIR and RUNS_DIR"

here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../.." && pwd -P)
fixture=$here/fixtures/$task
# The run starts in another folder, so both paths must be absolute.
case $CONDITIONS_DIR in /*) conditions=$CONDITIONS_DIR ;; *) conditions=$PWD/$CONDITIONS_DIR ;; esac
case $RUNS_DIR in /*) runs=$RUNS_DIR ;; *) runs=$PWD/$RUNS_DIR ;; esac
results=$runs/$task-$cond-$n
tmpbase=${TMPDIR:-/tmp}
tmpbase=${tmpbase%/}
python3 -c 'import os, sys
runs, root = (os.path.realpath(p) for p in sys.argv[1:])
sys.exit(runs == root or runs.startswith(root + os.sep))' "$runs" "$root" || die "RUNS_DIR is inside the repository: $runs"

cmd=(env -u CLAUDE_CODE_AGENT -u CLAUDE_CODE_MESSAGING_SOCKET -u CLAUDE_CODE_MESSAGING_TOKEN
  claude -p --model sonnet --output-format stream-json --setting-sources project)
[ "$cond" = none ] || cmd+=(--plugin-dir "$conditions/$cond/plugins/coding")
cmd+=(--disallowedTools AskUserQuestion --max-budget-usd 1.00)

if [ -n "$dry" ]; then
  printf 'cd %s/run-XXXXXX &&' "$tmpbase"
  printf ' %q' "${cmd[@]}"
  printf ' < %q > %q 2> %q\n' "$fixture/prompt.txt" "$results/stream.jsonl" "$results/stderr.log"
  exit 0
fi

[ -f "$conditions/commit" ] || die "no built conditions in $conditions"
[ "$cond" = none ] || [ -d "$conditions/$cond/plugins/coding" ] || die "no plugin for $cond in $conditions"
[ ! -e "$results" ] || die "already exists: $results"
mkdir -p "$results"
cp "$conditions/commit" "$results/plugin_commit"

# The task repository gets a neutral name, so that the path tells the model nothing.
work=$(mktemp -d "$tmpbase/run-XXXXXX")
cp -R "$fixture/repo/." "$work"
find "$work" -name __pycache__ -prune -exec rm -rf {} +
repo_git() {
  git -C "$work" -c user.name=dev -c user.email=dev@example.com -c commit.gpgsign=false \
    -c core.hooksPath=/dev/null -c core.excludesFile=/dev/null "$@"
}
repo_git init -q
repo_git add -A
repo_git commit -q -m "initial commit"
base=$(repo_git rev-parse HEAD)

status=0
(cd "$work" && export -n CONDITIONS_DIR RUNS_DIR && "${cmd[@]}") \
  <"$fixture/prompt.txt" >"$results/stream.jsonl" 2>"$results/stderr.log" || status=$?
echo "$status" >"$results/exit_code"

# Against the first commit, so that commits the run made are in the diff too.
repo_git add -A
repo_git diff --cached --binary --no-ext-diff --no-color --src-prefix=a/ --dst-prefix=b/ "$base" >"$results/diff.patch"
python3 - "$results/stream.jsonl" >"$results/total_cost_usd" <<'EOF'
import json
import sys

cost = ""
with open(sys.argv[1], encoding="utf-8", errors="replace") as handle:
    for line in handle:
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if isinstance(event, dict) and event.get("type") == "result":
            cost = event.get("total_cost_usd", "")
print(cost)
EOF
# A later run must not find this run's solution.
rm -rf "$work"
exit "$status"
