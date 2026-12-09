#!/bin/bash
# Test run.sh and schedule.sh without a model (issue #25). Usage: test-runner.sh
# A stub `claude` first on PATH stands in for the model. Exits non-zero if one check fails
# or if the number of checks differs from the expected one, so a test that stops early fails too.
set -u

here=$(cd "$(dirname "$0")" && pwd -P)
expected_checks=60
[ "$(id -u)" -ne 0 ] || { echo "test-runner: do not run as root; the set-up failure test needs a permission error"; exit 1; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/test-runner.XXXXXX") || exit 1
# A background child that a failed test leaves alive is killed here too.
trap 'chmod -R u+rwX "$tmp" 2>/dev/null; [ ! -s "$tmp/stub.child" ] || kill -KILL "$(cat "$tmp/stub.child")" 2>/dev/null; rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
mkdir -p "$tmp/bin" "$tmp/t" "$tmp/home" "$tmp/conds/full/plugins/coding/skills" "$tmp/tpl/hooks"

failures=0
checks=0
# check <name> <expected> <actual>
check() {
  checks=$((checks + 1))
  if [ "$2" != "$3" ]; then
    failures=$((failures + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
  fi
}

# ---- the printed command (--dry-run) ----
scratch=/tmp/t/run-XXXXXX
env_part='env -i GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME=/home/t PATH=/usr/bin:/bin USER=t LOGNAME=t SHELL=/bin/sh TMPDIR=/tmp/t LANG=C TERM=dumb'
claude_part='claude -p --verbose --model sonnet --output-format stream-json --setting-sources project'
perm_part='--permission-mode dontAsk --allowedTools Edit\(./\*\*\) Write\(./\*\*\) Bash\(python3\ -m\ unittest\) Bash\(python3\ -m\ unittest\ \*\) Bash\(git\ add\ \*\) Bash\(git\ commit\ \*\) --disallowedTools AskUserQuestion Edit\(./.git/\*\*\) Write\(./.git/\*\*\) --max-budget-usd 1.00'
# The script of the time limit: it starts claude in its own process group and kills the group on alarm or signal.
limit_script='my $t = shift; my $pid = fork; defined $pid or die "fork: $!"; if (!$pid) { setpgrp(0, 0); exec @ARGV; die "exec: $!" } my $end = sub { kill "KILL", -$pid; kill "KILL", $pid; waitpid $pid, 0; exit $_[0] }; $SIG{ALRM} = sub { $end->(142) }; $SIG{$_} = sub { $end->(130) } for qw(INT TERM HUP); alarm $t; waitpid $pid, 0; exit($? & 127 ? 128 + ($? & 127) : $? >> 8)'
perl_part="/usr/bin/perl -e $(printf '%q' "$limit_script") 1800"
io_part="< $scratch/prompt.txt > $scratch/out/stream.jsonl 2> $scratch/out/stderr.log"
expected_plugin="cd $scratch/repo && $env_part $perl_part $claude_part --plugin-dir $scratch/plugin $perm_part $io_part"
expected_none="cd $scratch/repo && $env_part $perl_part $claude_part $perm_part $io_part"

dry() {
  env -i HOME=/home/t PATH=/usr/bin:/bin USER=t LOGNAME=t SHELL=/bin/sh TMPDIR=/tmp/t LANG=C TERM=dumb \
    CONDITIONS_DIR="$tmp/conds" RUNS_DIR="$tmp/runs" /bin/bash "$here/run.sh" --dry-run A3 "$1" 1
}
all_dry=
for cond in none r5-9 full skill-only; do
  line=$(dry "$cond")
  check "dry-run $cond exits 0" 0 $?
  all_dry="$all_dry$line"
  case $cond in
    none) check "dry-run none: command" "$expected_none" "$line" ;;
    *) check "dry-run $cond: command" "$expected_plugin" "$line" ;;
  esac
done
# The line is not empty (the grep below would pass on nothing) and holds no condition name.
check "dry-run output is not empty" 4 "$(printf '%s' "$all_dry" | grep -o 'claude -p ' | wc -l | tr -d ' ')"
check "dry-run output names no condition" 0 "$(printf '%s' "$all_dry" | grep -c -E 'none|r5-9|full|skill-only')"
check "dry-run creates no run folder" 0 "$(ls "$tmp/t" | wc -l | tr -d ' ')"

# ---- a run with a stub claude ----
# The stub is a perl script that records the environment names and then runs a bash body. A bash stub would
# not do: bash 3.2 drops an OLDPWD from its environment at start, so the stub could not see one.
make_stub() {
  cat >"$tmp/bin/claude" <<'EOF'
#!/usr/bin/perl
open my $f, ">", "@TMP@/stub.envnames" or die;
print $f join(" ", sort grep { !/^(PWD|SHLVL|_)$/ } keys %ENV), " ";
close $f;
exec "/bin/bash", "@TMP@/stub-body.sh", @ARGV;
EOF
  sed -i '' "s#@TMP@#$tmp#g" "$tmp/bin/claude"
  chmod +x "$tmp/bin/claude"
  cat >"$tmp/stub-body.sh" <<EOF
printf ' %s' "\$@" >"$tmp/stub.args"
echo "\$PWD" >"$tmp/stub.cwd"
cat >"$tmp/stub.stdin"
ls -A .git | tr '\n' ' ' >"$tmp/stub.gitls"
git zz >/dev/null 2>&1
echo \$? >"$tmp/stub.aliasrc"
echo new >new.txt
git add new.txt
git commit -q -m stub
git log -1 --format=%an >"$tmp/stub.author"
$1
EOF
}
# The user's global git config has a template with a hook and an alias that leaves a mark.
printf '[init]\n\ttemplateDir = %s\n[alias]\n\tzz = !touch %s/alias-ran\n[user]\n\tname = Real Person\n' "$tmp/tpl" "$tmp" >"$tmp/home/.gitconfig"
printf '#!/bin/sh\nexit 1\n' >"$tmp/tpl/hooks/pre-commit"
chmod +x "$tmp/tpl/hooks/pre-commit"
echo abc >"$tmp/conds/commit"
echo skill >"$tmp/conds/full/plugins/coding/skills/marker.txt"
agent_path=$tmp/bin:/usr/bin:/bin
make_stub 'echo "{\"type\":\"result\",\"total_cost_usd\":0.5}"'
# The real claude must be out of reach, or a broken PATH would call a model.
check "stub claude is first on PATH" "$tmp/bin/claude" "$(env -i PATH="$agent_path" /bin/bash -c 'command -v claude')"
[ "$(env -i PATH="$agent_path" /bin/bash -c 'command -v claude')" = "$tmp/bin/claude" ] || { echo "test-runner: stop, claude is not the stub"; exit 1; }

run() { # run <task> <cond> <n> [VAR=value ...]: the caller's environment is not passed on
  local task=$1 cond=$2 n=$3
  shift 3
  env -i HOME="$tmp/home" PATH="$agent_path" USER=t LOGNAME=t SHELL=/bin/sh TMPDIR="$tmp/t" LANG=C TERM=dumb \
    CONDITIONS_DIR="$tmp/conds" RUNS_DIR="$tmp/runs" "$@" /bin/bash "$here/run.sh" "$task" "$cond" "$n" 2>"$tmp/run.err"
}

# bash 3.2 drops an OLDPWD from its environment at start, so an OLDPWD variable would never reach run.sh.
# BASH_ENV runs two cd commands in the shell of run.sh before the script starts, so OLDPWD is set and exported there.
# A run.sh that passed OLDPWD on would then show it in the environment names that the stub records.
# CONDITIONS_DIR and RUNS_DIR are in the environment of run.sh and must not reach claude either.
printf 'cd "%s" && cd "%s"\n' "$tmp/t" "$tmp" >"$tmp/set-oldpwd.sh"
run A3 full 1 BASH_ENV="$tmp/set-oldpwd.sh" CLAUDE_CODE_FOO=1 HARNESS_ROLE=worker ANTHROPIC_API_KEY=k FOO=bar
check "run exits 0" 0 $?
r=$tmp/runs/A3-full-1
norm() { sed 's/run-[A-Za-z0-9]\{6\}/run-XXXXXX/g'; }
check "run: argv of the claude process" \
  " -p --verbose --model sonnet --output-format stream-json --setting-sources project --plugin-dir /tmp/t/run-XXXXXX/plugin --permission-mode dontAsk --allowedTools Edit(./**) Write(./**) Bash(python3 -m unittest) Bash(python3 -m unittest *) Bash(git add *) Bash(git commit *) --disallowedTools AskUserQuestion Edit(./.git/**) Write(./.git/**) --max-budget-usd 1.00" \
  "$(norm <"$tmp/stub.args" | sed "s#$tmp/t#/tmp/t#g")"
check "run: environment names of the claude process" \
  "GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM HOME LANG LOGNAME PATH SHELL TERM TMPDIR USER " "$(cat "$tmp/stub.envnames")"
check "run: working directory of the claude process" "$tmp/t/run-XXXXXX/repo" "$(norm <"$tmp/stub.cwd")"
check "run: stdin is the prompt" "$(cat "$here/fixtures/A3/prompt.txt")" "$(cat "$tmp/stub.stdin")"
check "run: the copy has no template or hook folder" 0 "$(grep -c hooks "$tmp/stub.gitls")"
check "run: the user's global git config is not read" "no" "$([ -e "$tmp/alias-ran" ] && echo yes || echo no)"
check "run: the commit of the agent has the neutral identity" "dev" "$(cat "$tmp/stub.author")"
check "run: stdout is saved" '{"type":"result","total_cost_usd":0.5}' "$(cat "$r/stream.jsonl")"
check "run: cost row" 0.5 "$(cat "$r/total_cost_usd")"
check "run: exit_code row" 0 "$(cat "$r/exit_code")"
check "run: timed_out row" no "$(cat "$r/timed_out")"
check "run: plugin_commit row" abc "$(cat "$r/plugin_commit")"
check "run: diff holds the agent's commit" 1 "$(grep -c '^+++ b/new.txt' "$r/diff.patch")"
check "run: no scratch folder is left" 0 "$(ls "$tmp/t" | wc -l | tr -d ' ')"
check "run: the results folder holds these files" "diff.patch exit_code plugin_commit stderr.log stream.jsonl timed_out total_cost_usd " "$(ls "$r" | tr '\n' ' ')"
before=$(cat "$r/stream.jsonl")
run A3 full 1
check "a finished run is not run again" 1 $?
check "a finished run is not overwritten" "$before" "$(cat "$r/stream.jsonl")"

# ---- a failed set-up can be rerun ----
chmod 000 "$tmp/conds/full/plugins/coding/skills/marker.txt"
run A5 full 1
status=$?
check "set-up failure: exit is non-zero" yes "$([ $status -ne 0 ] && echo yes || echo no)"
check "set-up failure: no scratch folder is left" 0 "$(ls "$tmp/t" | wc -l | tr -d ' ')"
check "set-up failure: no results folder is left" no "$([ -e "$tmp/runs/A5-full-1" ] && echo yes || echo no)"
chmod 644 "$tmp/conds/full/plugins/coding/skills/marker.txt"
run A5 full 1
check "set-up failure: the rerun works" 0 $?
check "set-up failure: the rerun has results" yes "$([ -e "$tmp/runs/A5-full-1/exit_code" ] && echo yes || echo no)"

# ---- the time limit ----
make_stub 'exec sleep 30'
start=$SECONDS
run A4 full 1 RUN_TIMEOUT_SECONDS=1
status=$?
elapsed=$((SECONDS - start))
check "timeout: exit status" 142 $status
check "timeout: the run is stopped early" yes "$([ $elapsed -lt 20 ] && echo yes || echo no)"
check "timeout: timed_out row" yes "$(cat "$tmp/runs/A4-full-1/timed_out")"
check "timeout: exit_code row" 142 "$(cat "$tmp/runs/A4-full-1/exit_code")"
check "timeout: no scratch folder is left" 0 "$(ls "$tmp/t" | wc -l | tr -d ' ')"
check "timeout: the results are complete" "diff.patch exit_code plugin_commit stderr.log stream.jsonl timed_out total_cost_usd " "$(ls "$tmp/runs/A4-full-1" | tr '\n' ' ')"
run A4 none 1 RUN_TIMEOUT_SECONDS=0
check "timeout: 0 is refused" 1 $?

# ---- the process group ends with the run ----
# The stub starts a background child, then waits. A kill of the stub alone would leave the child alive.
alive() { kill -0 "$1" 2>/dev/null && echo yes || echo no; }
wait_dead() { # wait_dead <pid>: poll up to 5 s for the process to end
  local i=0
  while [ "$(alive "$1")" = yes ] && [ $i -lt 50 ]; do
    sleep 0.1
    i=$((i + 1))
  done
  alive "$1"
}
make_stub 'sleep 60 &
echo $! >"'"$tmp"'/stub.child"
sleep 30'
run A6 full 1 RUN_TIMEOUT_SECONDS=1
check "process group: the timeout run ends with 142" 142 $?
check "process group: the background child is dead after a timeout" no "$(wait_dead "$(cat "$tmp/stub.child")")"
check "process group: no scratch folder is left" 0 "$(ls "$tmp/t" | wc -l | tr -d ' ')"
# A signal to the process that starts claude ends the group too. The stub reports that process as its parent.
rm -f "$tmp/stub.child" "$tmp/stub.parent"
make_stub 'sleep 60 &
echo $! >"'"$tmp"'/stub.child"
echo $PPID >"'"$tmp"'/stub.parent"
sleep 30'
run A7 full 1 RUN_TIMEOUT_SECONDS=100 &
runner=$!
i=0
while [ ! -s "$tmp/stub.parent" ] && [ $i -lt 100 ]; do
  sleep 0.1
  i=$((i + 1))
done
kill -TERM "$(cat "$tmp/stub.parent")"
wait $runner
check "process group: a signal ends the run with 130" 130 "$(cat "$tmp/runs/A7-full-1/exit_code")"
check "process group: the background child is dead after a signal" no "$(wait_dead "$(cat "$tmp/stub.child")")"

# ---- the order (schedule.sh) ----
s1=$("$here/schedule.sh" 1)
s1b=$("$here/schedule.sh" 1)
s2=$("$here/schedule.sh" 2)
check "schedule: lines" 64 "$(printf '%s\n' "$s1" | wc -l | tr -d ' ')"
check "schedule: distinct lines" 64 "$(printf '%s\n' "$s1" | sort -u | wc -l | tr -d ' ')"
check "schedule: tasks" "A1 A2 A3 A4 A5 A6 A7 A8" "$(printf '%s\n' "$s1" | awk '{print $1}' | sort -u | tr '\n' ' ' | sed 's/ $//')"
check "schedule: conditions" "full none r5-9 skill-only" "$(printf '%s\n' "$s1" | awk '{print $2}' | sort -u | tr '\n' ' ' | sed 's/ $//')"
for block in 1 2; do
  check "schedule: block $block lines" 32 "$(printf '%s\n' "$s1" | awk -v b=$block '$3 == b' | wc -l | tr -d ' ')"
  check "schedule: block $block, each task and condition once" 32 \
    "$(printf '%s\n' "$s1" | awk -v b=$block '$3 == b {print $1, $2}' | sort -u | wc -l | tr -d ' ')"
done
# Each block must have its own order. If block 2 repeated block 1, an order effect (a warm cache, a drift in the
# model) would line up with the condition in both blocks and look like a condition effect.
check "schedule: block 2 has another order than block 1" different \
  "$([ "$(printf '%s\n' "$s1" | awk '$3 == 1 {print $1, $2}')" = "$(printf '%s\n' "$s1" | awk '$3 == 2 {print $1, $2}')" ] && echo same || echo different)"
check "schedule: only blocks 1 and 2" "1 2" "$(printf '%s\n' "$s1" | awk '{print $3}' | sort -u | tr '\n' ' ' | sed 's/ $//')"
check "schedule: same seed, same output" "$s1" "$s1b"
check "schedule: another seed, another order" different "$([ "$s1" = "$s2" ] && echo same || echo different)"
"$here/schedule.sh" abc >/dev/null 2>&1
check "schedule: a seed that is no number is refused" 1 $?

echo "$checks checks, $failures failed"
[ "$failures" -eq 0 ] && [ "$checks" -eq "$expected_checks" ] || {
  [ "$checks" -eq "$expected_checks" ] || echo "FAIL expected $expected_checks checks, ran $checks"
  exit 1
}
echo "all checks passed"
