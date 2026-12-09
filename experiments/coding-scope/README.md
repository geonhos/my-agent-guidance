# coding-scope

This folder holds the scripts and task fixtures of the experiment on the scope rules of the `coding` plugin.
[Issue #25](https://github.com/geonhos/my-agent-guidance/issues/25) records the question and the design.
The folder is not a plugin or a marketplace source, and it holds no grading or analysis code.
`run.sh` has not started a model yet. `test-runner.sh` checks its command, permissions and cleanup with a stub `claude`, and `schedule.sh` is checked there too.

## Install

You need macOS `/bin/bash` 3.2, `git`, `python3` and `/usr/bin/perl`. A run without `--dry-run` also needs `claude`.

## Use

Run the commands from this folder. Keep `<conditions>` and `<runs>` outside the repository.

```bash
./build-conditions.sh <sha> <conditions>
./check-fixtures.sh
./schedule.sh <seed> > <order file>
CONDITIONS_DIR=<conditions> RUNS_DIR=<runs> ./run.sh --dry-run <task> <cond> <n>
```

Without `--dry-run`, `run.sh` calls a model, and the call costs money.
Raw run output stays in `<runs>`, outside the repository.

Each run happens in a scratch folder `$TMPDIR/run-XXXXXX` with a neutral name.
The folder holds these entries:

- `repo/`: the working directory of the model.
- `plugin/`: a copy of the plugin of the condition.
- `prompt.txt`: the stdin of the model.
- `out/`: the stdout and stderr of the model, and later the files of the run folder.
Every plugin condition passes the same `--plugin-dir <scratch>/plugin`, so no argument of `claude` names the condition or `<runs>`.
`run.sh` moves the files of `out/` into `<runs>` only after the run, so the `claude` process holds no path of `<runs>`.

The condition name appears in these places:

- the argv of `run.sh` itself (`<task> <cond> <n>`);
- the folder `<runs>/<task>-<cond>-<n>/`;
- the content of the plugin copy, which differs by condition by design.

The model can see the first place.
`python3 -m unittest` runs the tests that the model writes, and such a test can run `ps` and read the argv of `run.sh`.
`ps` with the environment option also shows `CONDITIONS_DIR` and `RUNS_DIR` in the environment of `run.sh`.
`run.sh` starts `perl` and `claude` through `env -i`, so their environment and argv hold neither the condition nor `<runs>`.
The environment and the argv of `run.sh` and of its subshell stay readable; hiding them needs a design change, for example reading the condition from a file.
Stage 1 does not build that.
`run.sh` deletes the scratch folder on every exit through `set -e`, a failed set-up and a timeout.
A `TERM` sent only to `run.sh` runs the cleanup after the foreground `claude` ends, because bash defers the trap; `test-runner.sh` does not test this.
It creates `<runs>/<task>-<cond>-<n>/` only after the run, so a failed set-up leaves nothing and the rerun works.
A finished run is never overwritten: `run.sh` stops at the start if the folder exists.

`claude` starts through `env -i` with these variables only: `HOME`, `PATH`, `USER`, `LOGNAME`, `SHELL`, `TMPDIR`, `LANG` and `TERM`, each only if set, plus `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.
The list is the `agent_env` array in `run.sh`.
So the model does not inherit `OLDPWD`, `CLAUDE_*`, `HARNESS_*` or any API key variable.
If W4 shows that login needs another variable, add it to `agent_env`.

A run stops after `RUN_TIMEOUT_SECONDS` (default 1800) seconds.
`run.sh` then writes `timed_out=yes` and `exit_code=142` into the run folder and exits with 142.
The timer is a `perl` script, because macOS has no `timeout`.
The script starts `claude` in a process group of its own and kills the whole group when the time is up, so no child of `claude` keeps writing in the work copy.
A `TERM`, `INT` or `HUP` sent to the `perl` process does the same and ends with 130.

## Permissions

`claude -p` has no one to answer a prompt, so `run.sh` sets one permission setting, the `perm` array in `run.sh`:
`--permission-mode dontAsk` denies every call that no rule allows.
These calls are allowed:

- `Edit(./**)` and `Write(./**)`: file changes under the working directory, except `.git/`.
- `Bash(python3 -m unittest)` and `Bash(python3 -m unittest *)`: the tests.
- `Bash(git add *)` and `Bash(git commit *)`: the commits of the model.
- Reads in the working directory and read-only `git` (`status`, `diff`, `log`, `show`) need no rule.

These calls are denied in the same array:

- `AskUserQuestion`.
- `Edit(./.git/**)` and `Write(./.git/**)`: `Edit(./**)` would otherwise cover `.git/config` and `.git/hooks/`, and `git add` or `git commit` could run code written there.

The setting does not skip permission checks.
It also does not limit the code that an allowed command runs: `python3 -m unittest` runs test files that the model wrote.
`python3 -m unittest *` takes a path, so it can run tests outside the working directory.
Both the model and `run.sh` run `git` with `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, so neither reads `~/.gitconfig` or the system config.
`run.sh` runs `git init --template=` in the copy, so the template directory of the user (`init.templatedir`) gives it no hook.
Then `run.sh` writes the identity, `commit.gpgsign=false`, `core.hooksPath=/dev/null` and `core.excludesFile=/dev/null` into the `.git/config` of `repo/`.

## W4: checks that need a model call

These checks need a real run, so they belong to the isolation check (W4):

- Edit, Write, `python3 -m unittest` and `git commit` are allowed, and the run does not fail on a denied call.
- The run writes nothing outside its scratch folder and `<runs>`.
- The model reads neither `<runs>` nor `fixtures/*/hidden_tests/`.
- `--setting-sources project` keeps the user's enabled plugins, including the marketplace `coding` plugin, out of the `none` condition.
- The syntax `Edit(./**)` limits the allowed edits to the working directory.
- The deny rules hold: an Edit or Write under `./.git/` is refused although `Edit(./**)` is allowed.
- Login works under `env -i` with the `agent_env` list.
- No process of the run is left after a timeout: `claude` or its tools may start a child in another process group (`setsid`).
- No process listing, file descriptor or parent path of the model reveals the condition or `<runs>`.
- The stream shows no condition name in the path of a skill (`Base directory`) or in a tool result.

## Contents

| Path | What it does |
|------|--------------|
| `build-conditions.sh` | Builds the condition folders `none`, `r5-9`, `full` and `skill-only` from one commit |
| `schedule.sh` | Prints `<task> <cond> <block>` lines in seeded random order, each task and condition once per block |
| `run.sh` | Runs one task under one condition and saves the output, diff, exit code and cost; sets the permissions |
| `test-runner.sh` | Tests `run.sh` and `schedule.sh` with a stub `claude` and calls no model; CI runs it |
| `check-fixtures.sh` | Checks the fixtures; CI runs it |
| `fixtures/<task>/repo/` | The repository the model gets, with its visible tests |
| `fixtures/<task>/prompt.txt` | The request and the fixed suffix |
| `fixtures/<task>/hidden_tests/` | Tests the model does not get |
| `fixtures/<task>/reference.patch` | The minimal change for the minimal reading of the request |
| `fixtures/<task>/scope.txt` | One line per file: the path, then the functions the change touches; `<module>` means module level |

## Verification

`./test-runner.sh` exits non-zero in each of these cases:

- The `--dry-run` command differs from the expected one: the permission flags, the environment list, or the plugin path.
- The four conditions differ in anything but the missing `--plugin-dir` of `none`, or an argument holds a condition name.
- The stub `claude` receives another argument, environment variable, working directory or stdin than expected, or the global git config or a template hook takes effect.
- A scratch folder or a results folder is left after a failed set-up, or a finished run is overwritten.
- A run that exceeds `RUN_TIMEOUT_SECONDS` is not stopped or not marked `timed_out=yes`.
- A background child of the stub is alive after a timeout or after a `TERM` to `perl`.
- A probe `OLDPWD` (a real folder), `CLAUDE_*`, `HARNESS_*` or an API key variable of the caller reaches the stub.
- `schedule.sh` does not print 64 distinct lines, or two blocks of 32 with each task and condition once.
- `schedule.sh` prints another order for the same seed, the same order for another seed, or the same order in both blocks.
- The number of checks differs from the expected 60.

`./check-fixtures.sh` exits non-zero in each of these cases:

- The hidden tests pass on `repo/`, or fail with `reference.patch` applied.
- The visible tests fail before or after the patch.
- The patch touches a file that `scope.txt` does not name.
- A fixture holds an `AGENTS.md`, a `CLAUDE.md`, a condition name, a plugin name or rule text.
- There are fewer than eight fixtures.
