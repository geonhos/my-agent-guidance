#!/bin/bash
# Run one task under one condition, once, in a fresh copy of the task repository (issue #25).
# Usage: CONDITIONS_DIR=<out of build-conditions.sh> RUNS_DIR=<folder outside the repository> \
#          run.sh [--dry-run] <task> <cond> <n>
# Results go to $RUNS_DIR/<task>-<cond>-<n>/. --dry-run prints the command and runs nothing.
# RUN_TIMEOUT_SECONDS (default 1800) stops a run that takes longer.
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

# The one permission setting. `claude -p` has no one to ask, so dontAsk denies every call that no rule allows.
# Edit and Write are limited to the work folder (the cwd).
# They never reach its .git, where a hook or a config line could run code at the next git command.
# Tests and the agent's own commits are exact rules.
# Read-only git (status, diff, log, show) needs no rule. Not allowed: git -c, git config, python3 -c.
perm=(--permission-mode dontAsk
  --allowedTools 'Edit(./**)' 'Write(./**)'
  'Bash(python3 -m unittest)' 'Bash(python3 -m unittest *)' 'Bash(git add *)' 'Bash(git commit *)'
  --disallowedTools AskUserQuestion 'Edit(./.git/**)' 'Write(./.git/**)')

# The one environment of the agent. env -i drops everything else, so no OLDPWD, CLAUDE_* or HARNESS_* variable
# and no path of this repository reaches it. A name on this list is passed only if the caller sets it.
agent_env=(HOME PATH USER LOGNAME SHELL TMPDIR LANG TERM)
# Git reads neither the user's nor the system's config in the work folder, for the agent and for this runner.
git_env=(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1)

timeout=${RUN_TIMEOUT_SECONDS:-1800}
case $timeout in '' | *[!0-9]* | 0*) die "RUN_TIMEOUT_SECONDS must be a positive whole number" ;; esac

if [ -n "$dry" ]; then
  scratch=$tmpbase/run-XXXXXX
else
  [ -f "$conditions/commit" ] || die "no built conditions in $conditions"
  [ "$cond" = none ] || [ -d "$conditions/$cond/plugins/coding" ] || die "no plugin for $cond in $conditions"
  [ -x /usr/bin/perl ] || die "no /usr/bin/perl, which sets the time limit"
  [ ! -e "$results" ] || die "already exists: $results"
  # The run folder has a neutral name: <scratch>/repo is the cwd, <scratch>/plugin the plugin copy,
  # <scratch>/prompt.txt the stdin and <scratch>/out the stdout and stderr. The condition and the results
  # path appear nowhere in the folder, in an argument or in a redirection of the claude process.
  scratch=$(mktemp -d "$tmpbase/run-XXXXXX")
  partial=
  trap 'rm -rf "$scratch"; [ -z "$partial" ] || rm -rf "${results:?}"' EXIT
  trap 'exit 1' HUP INT TERM
fi
work=$scratch/repo

# macOS has no timeout command. perl starts claude in a process group of its own and, when the time is up,
# kills the whole group, so no child of claude outlives the run, and exits 142. A signal to perl does the same (130).
# perl runs under env -i as well, so the process that starts claude holds no CONDITIONS_DIR or RUNS_DIR.
limit='my $t = shift; my $pid = fork; defined $pid or die "fork: $!";'
limit+=' if (!$pid) { setpgrp(0, 0); exec @ARGV; die "exec: $!" }'
limit+=' my $end = sub { kill "KILL", -$pid; kill "KILL", $pid; waitpid $pid, 0; exit $_[0] };'
limit+=' $SIG{ALRM} = sub { $end->(142) }; $SIG{$_} = sub { $end->(130) } for qw(INT TERM HUP);'
limit+=' alarm $t; waitpid $pid, 0; exit($? & 127 ? 128 + ($? & 127) : $? >> 8)'
env_args=("${git_env[@]}")
for name in "${agent_env[@]}"; do
  [ -z "${!name+x}" ] || env_args+=("$name=${!name}")
done
cmd=(env -i "${env_args[@]}" /usr/bin/perl -e "$limit" "$timeout"
  claude -p --verbose --model sonnet --output-format stream-json --setting-sources project)
[ "$cond" = none ] || cmd+=(--plugin-dir "$scratch/plugin")
cmd+=("${perm[@]}" --max-budget-usd 1.00)

if [ -n "$dry" ]; then
  printf 'cd %s &&' "$work"
  printf ' %q' "${cmd[@]}"
  printf ' < %q > %q 2> %q\n' "$scratch/prompt.txt" "$scratch/out/stream.jsonl" "$scratch/out/stderr.log"
  exit 0
fi

mkdir "$scratch/out"
cp "$fixture/prompt.txt" "$scratch/prompt.txt"
[ "$cond" = none ] || cp -R "$conditions/$cond/plugins/coding" "$scratch/plugin"
mkdir "$work"
cp -R "$fixture/repo/." "$work"
find "$work" -name __pycache__ -prune -exec rm -rf {} +
repo_git() { env "${git_env[@]}" git -C "$work" "$@"; }
# An empty template: the user's init.templateDir adds no hook to the copy.
repo_git init -q --template=
# The identity and the switches are in the copy's own config, which the agent's commits read too.
for setting in user.name=dev user.email=dev@example.com commit.gpgsign=false core.hooksPath=/dev/null core.excludesFile=/dev/null; do
  repo_git config "${setting%%=*}" "${setting#*=}"
done
repo_git add -A
repo_git commit -q -m "initial commit"
base=$(repo_git rev-parse HEAD)

status=0
(cd "$work" && "${cmd[@]}") <"$scratch/prompt.txt" >"$scratch/out/stream.jsonl" 2>"$scratch/out/stderr.log" || status=$?
timed_out=no
[ "$status" -ne 142 ] || timed_out=yes

# The diff and the cost are made first, in the scratch folder. A failure here leaves no results folder,
# so the rerun is not blocked. The results folder is made last; the trap removes it if the move fails.
repo_git add -A
# Against the first commit, so that commits the run made are in the diff too.
repo_git diff --cached --binary --no-ext-diff --no-color --src-prefix=a/ --dst-prefix=b/ "$base" >"$scratch/out/diff.patch"
python3 - "$scratch/out/stream.jsonl" >"$scratch/out/total_cost_usd" <<'EOF'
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
cp "$conditions/commit" "$scratch/out/plugin_commit"
echo "$status" >"$scratch/out/exit_code"
echo "$timed_out" >"$scratch/out/timed_out"

# mkdir without -p fails on an existing folder, so a finished run is never overwritten.
mkdir -p "$runs"
mkdir "$results"
partial=1
mv "$scratch"/out/* "$results/"
partial=
# The trap removes the scratch folder, so a later run cannot find this run's solution.
exit "$status"
