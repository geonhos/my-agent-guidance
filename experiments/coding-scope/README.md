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

## Contents

| Path | What it does |
|------|--------------|
| `build-conditions.sh` | Builds the condition folders `none`, `r5-9`, `full` and `skill-only` from one commit |
| `schedule.sh` | Prints `<task> <cond> <block>` lines in seeded random order, each task and condition once per block |
| `run.sh` | Runs one task under one condition and saves the output, diff, exit code and cost |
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
