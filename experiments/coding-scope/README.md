# coding-scope

This folder holds the scripts and task fixtures of the experiment on the scope rules of the `coding` plugin.
[Issue #25](https://github.com/geonhos/my-agent-guidance/issues/25) records the question and the design.
The folder is not a plugin or a marketplace source, and it holds no grading or analysis code.
`run.sh` has not started a model yet: only its `--dry-run` output is checked.

## Install

You need macOS `/bin/bash` 3.2, `git` and `python3`. A run without `--dry-run` also needs `claude`.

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
The folder holds `repo/`, the working directory of the model, and `plugin/`, a copy of the plugin of the condition.
Every plugin condition passes the same `--plugin-dir <scratch>/plugin`, so no path or argument names the condition.
The condition name appears only under `<runs>/<task>-<cond>-<n>/`.
`run.sh` deletes the scratch folder after the run.

## Permissions

`claude -p` has no one to answer a prompt, so `run.sh` sets one permission setting, the `perm` array in `run.sh`:
`--permission-mode dontAsk` denies every call that no rule allows.
These calls are allowed:

- `Edit(./**)` and `Write(./**)`: file changes under the working directory.
- `Bash(python3 -m unittest)` and `Bash(python3 -m unittest *)`: the tests.
- `Bash(git add *)` and `Bash(git commit *)`: the commits of the model.
- Reads in the working directory and read-only `git` (`status`, `diff`, `log`, `show`) need no rule.

The setting does not skip permission checks.
It also does not limit the code that an allowed command runs: `python3 -m unittest` runs test files that the model wrote.
Before a run, `run.sh` writes the identity, `commit.gpgsign=false` and `core.hooksPath=/dev/null` into the `.git/config` of `repo/`, so the commits of the model do not read `~/.gitconfig`.

## W4: checks that need a model call

These checks need a real run, so they belong to the isolation check (W4):

- Edit, Write, `python3 -m unittest` and `git commit` are allowed, and the run does not fail on a denied call.
- The run writes nothing outside its scratch folder and `<runs>`.
- The model reads neither `<runs>` nor `fixtures/*/hidden_tests/`.
- `--setting-sources project` keeps the user's enabled plugins, including the marketplace `coding` plugin, out of the `none` condition.
- The syntax `Edit(./**)` limits the allowed edits to the working directory.
- The stream shows no condition name in the path of a skill (`Base directory`) or in a tool result.

## Contents

| Path | What it does |
|------|--------------|
| `build-conditions.sh` | Builds the condition folders `none`, `r5-9`, `full` and `skill-only` from one commit |
| `schedule.sh` | Prints `<task> <cond> <block>` lines in seeded random order, each task and condition once per block |
| `run.sh` | Runs one task under one condition and saves the output, diff, exit code and cost; sets the permissions |
| `check-fixtures.sh` | Checks the fixtures |
| `fixtures/<task>/repo/` | The repository the model gets, with its visible tests |
| `fixtures/<task>/prompt.txt` | The request and the fixed suffix |
| `fixtures/<task>/hidden_tests/` | Tests the model does not get |
| `fixtures/<task>/reference.patch` | The minimal change for the minimal reading of the request |
| `fixtures/<task>/scope.txt` | One line per file: the path, then the functions the change touches; `<module>` means module level |

## Verification

`./check-fixtures.sh` exits non-zero in each of these cases:

- The hidden tests pass on `repo/`, or fail with `reference.patch` applied.
- The visible tests fail before or after the patch.
- The patch touches a file that `scope.txt` does not name.
- A fixture holds an `AGENTS.md`, a `CLAUDE.md`, a condition name, a plugin name or rule text.
- There are fewer than eight fixtures.
