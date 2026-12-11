# coding-scope

This folder holds the scripts and task fixtures of the experiment on the scope rules of the `coding` plugin.
[Issue #25](https://github.com/geonhos/my-agent-guidance/issues/25) records the question and the design.
The folder is not a plugin or a marketplace source, and it holds no grading or analysis code.
The runner has not started a model yet. Its tests use a fake `claude`.
[BEHAVIOURS.md](BEHAVIOURS.md) states what the runner guarantees, with the test and the mutant of each guarantee.

## Install

You need macOS with `/bin/bash`, `git`, `/usr/bin/python3` (3.9 or later) and `/usr/sbin/lsof`. A paid run also needs `claude` on `PATH`.

## Use

Run the commands from this folder. Keep `<conditions>` and `<runs>` outside the repository, and give both as absolute paths.

1. Build the conditions and check the fixtures.

   ```bash
   ./build-conditions.sh <sha> <conditions>
   ./check-fixtures.sh
   ```

2. Write the order of the 64 jobs. This step calls no model.

   ```bash
   echo '{"seed": 1, "conditions": "<conditions>", "runs": "<runs>"}' | /usr/bin/python3 -I run.py order > <order file>
   ```

3. Run block 1. **Each job calls a model and costs money.**

   ```bash
   head -n 32 <order file> > <block file>
   /usr/bin/python3 -I run.py batch < <block file>
   ```

4. Check the cost of block 1, then run block 2 with `tail -n 32` in the same way.

`run.py run` takes one line of the order file on stdin.
The runner takes its input on stdin only. Do not redirect its output into `<runs>`, because the runner would then hold a file there.

The folder `<runs>/<task>-<condition>-<block>/` of a job holds `stream.jsonl`, `stderr.log`, `diff.patch`, `exit_code`, `timed_out`, `total_cost_usd`, `leftover_pids` and `plugin_commit`.

## After a failed run

1. Read `<runs>/<job>.failed-1/`. It holds the output of the paid call.
2. Make sure that no runner still works on the job.
3. Move `<job>.failed-1/` and a `.<job>.partial/` out of `<runs>`, and delete the empty `<job>/`.
4. Run the job again. It costs money again.

If the runner printed `the paid output is still in <folder>`, copy that folder before you delete it.

## Limits

- The runner builds no sandbox. A test that the model writes runs as your user.
  Such a test can open files outside the work copy by path, for example the hidden tests or `<runs>`, and can read process listings.
  The grading preparation, a later stage, will scan the record of each run for reads outside the work copy and flag it.
- A `KILL` signal to the runner leaves `claude` running, and leaves the claim and the scratch folder.
- `git` and `lsof` run in their own session with no time limit. After a signal, the runner waits as long as a helper hangs.
- A `KILL` signal to the runner's group leaves a running helper alive, and leaves the claim and the scratch folder.

## W4: checks that need a model call

- `claude -p` accepts the arguments, `Bash(python3 -m unittest *)`, `Edit(./**)` and the deny rules under `./.git/`, and denies other calls.
- Login works with the environment names that the agent gets.
- `--setting-sources project` keeps user plugins and hooks out, and each condition shows the expected hook block.
- The `result` event holds `total_cost_usd`, also when the budget stops a run.
- `claude` and its tools leave no process after a timeout or a normal exit. `leftover_pids` shows whether one of them calls `setsid`.
- `claude` writes outside the scratch folder only under `~/.claude/`, and the model reads neither `<runs>` nor `fixtures/`.

## Contents

| Path | What it does |
|------|--------------|
| `build-conditions.sh` | Builds the condition folders `none`, `r5-9`, `full` and `skill-only` from one commit |
| `run.py`, `runner/` | The runner: prints the order, runs the jobs and saves their results |
| `BEHAVIOURS.md` | The guarantees of the runner |
| `mutants.json`, `check_gate.py` | The mutants, and the gate that applies each one to a copy and requires its test to fail |
| `tests/` | The tests, with a fake `claude`; no test calls a model |
| `check-fixtures.sh` | Checks the fixtures; CI runs it |
| `fixtures/<task>/repo/` | The repository the model gets, with its visible tests |
| `fixtures/<task>/prompt.txt` | The request and the fixed suffix |
| `fixtures/<task>/hidden_tests/` | Tests the model does not get |
| `fixtures/<task>/reference.patch` | The minimal change for the minimal reading of the request |
| `fixtures/<task>/scope.txt` | One line per file: the path, then the functions the change touches; `<module>` means module level |

## Verification

CI runs these commands when this folder or the workflow `experiments.yml` changes. Run them from the repository root.

```bash
/usr/bin/python3 -I -m unittest discover -s experiments/coding-scope/tests -t experiments/coding-scope
/usr/bin/python3 -I experiments/coding-scope/check_gate.py
/bin/bash experiments/coding-scope/check-fixtures.sh
```

`./check-fixtures.sh` exits non-zero in each of these cases:

- The hidden tests pass on `repo/`, or fail with `reference.patch` applied.
- The visible tests fail before or after the patch.
- The patch touches a file that `scope.txt` does not name.
- A fixture holds an `AGENTS.md`, a `CLAUDE.md`, a condition name, a plugin name or rule text.
- There are fewer than eight fixtures.
