# Guarantees of the runner

Each row is one guarantee. This file is the only place that states them.
`check_gate.py` applies each mutant of `mutants.json` to a copy and requires its test to fail.

| id | guarantee | function | tests | mutants |
|----|-----------|----------|-------|---------|
| B01 | The conditions differ only in `--plugin-dir`; `none` has none. | `core.claude_argv` | `test_core.CommandTest.test_argv_per_condition` | `M01a` |
| B02 | The agent runs with `dontAsk`, the listed tools only, and no write under `.git`. | `core.claude_argv` | `test_core.CommandTest.test_permissions` | `M02a` `M02b` `M02c` |
| B03 | One call has a budget of 1.00 USD. | `core.claude_argv` | `test_core.CommandTest.test_budget_fixed` | `M03a` |
| B04 | The agent gets only the listed environment names and a git without global or system config. | `core.agent_env` | `test_core.CommandTest.test_agent_env` `test_cli.RunTest.test_claude_env` | `M04a` `M04b` |
| B05 | No argument, environment value, open file or working folder of the runner or claude names the job. | `run.main`, `run.run_job` | `test_cli.RunTest.test_nothing_names_the_job` | `M05a` `M05b` `M05c` `M05d` |
| B06 | The work copy is a new repository of the fixture's `repo/` only, with fixed identity and no hooks. | `store.prepare_work_copy` | `test_store.WorkCopyTest.test_prepare_work_copy` `test_cli.RunTest.test_work_copy_holds_the_fixture_repo_only` | `M06a` `M06b` `M06c` `M06d` |
| B07 | A bad input or a failed set-up stops the runner before the paid call and leaves nothing. | `run.run_job` | `test_cli.RunTest.test_preflight_before_model` `test_cli.RunTest.test_no_call_without_lsof` | `M07a` `M07b` `M07c` `M07d` `M07e` `M07f` |
| B08 | The job is claimed before the paid call, and a claimed, finished or half-saved job is not paid again. | `store.claim` | `test_store.ClaimTest.test_claim_is_exclusive` `test_cli.RunTest.test_finished_job_is_not_paid_again` `test_store.ClaimTest.test_claim_refuses_a_job_with_leftover_results` `test_cli.RunTest.test_claim_before_call` | `M08a` `M08b` `M08c` `M08d` |
| B09 | A job's results become final all at once, by one rename. | `store.keep` | `test_store.KeepTest.test_final_is_all_or_nothing` `test_store.KeepTest.test_results_saved` | `M09a` `M09b` |
| B10 | A failure after the paid call keeps the output in `<job>.failed-1`. | `store.keep` | `test_store.KeepTest.test_keep_paid_output_on_post_failure` `test_cli.RunTest.test_failure_after_call_keeps_output` | `M10a` `M10b` |
| B11 | The scratch folder stays until one set of results is saved. | `store.keep` | `test_store.KeepTest.test_scratch_removed_last` | `M11a` |
| B12 | A call ends after 30 minutes with exit status 142, and the results say so. | `proc.wait`, `run.run_job` | `test_proc.ProcTest.test_timeout_kills_group` `test_cli.RunTest.test_timeout_is_recorded` | `M12a` `M12b` |
| B13 | No process of claude's group survives the wait, however the wait ends. | `proc.wait` | `test_proc.ProcTest.test_normal_exit_kills_group` `test_proc.ProcTest.test_error_while_waiting_kills_group` `test_proc.ProcTest.test_timeout_kills_group` | `M13a` `M13b` `M13c` |
| B14 | A child that left the group but holds the scratch folder is killed and recorded. | `proc.kill_leftovers` | `test_proc.ProcTest.test_leftover_setsid_child` `test_cli.RunTest.test_leftover_child_is_killed_and_recorded` | `M14a` `M14b` |
| B15 | INT, TERM or HUP during a call kills it, keeps its output as failed, and exits 130. | `proc.Stop`, `proc.wait` | `test_cli.RunTest.test_signal_during_call` `test_proc.ProcTest.test_stop_kills_group` | `M15a` `M15b` |
| B16 | A signal before the call starts none and leaves nothing. | `run.run_job` | `test_cli.RunTest.test_signal_before_call_starts_none` | `M16a` |
| B17 | A signal after the call lets the save finish, then exits 130. | `run.run_job` | `test_cli.RunTest.test_signal_after_call_finishes_the_save` | `M17a` |
| B18 | The recorded cost is that of the last result event, or empty. | `core.parse_cost` | `test_core.CostTest.test_cost_parse` | `M18a` |
| B19 | The diff holds every change since the first commit and runs no program the agent configured. | `store.diff` | `test_store.WorkCopyTest.test_diff_includes_agent_commits` | `M19a` `M19b` |
| B20 | A job is one JSON line with known task, condition, number and absolute folders. | `core.parse_job` | `test_core.JobTest.test_parse_job_refuses_a_bad_job` | `M20a` `M20b` |
| B21 | `batch` reads every job before the first call and stops at the first failed job. | `run.run_jobs` | `test_cli.BatchTest.test_batch_stops_at_the_first_failed_job` `test_cli.BatchTest.test_batch_reads_every_job_before_the_first_call` | `M21a` `M21b` |
| B22 | The order comes from the seed: 2 blocks, each holds every task and condition once, in different orders. | `core.schedule` | `test_core.ScheduleTest.test_schedule` | `M22a` `M22b` |
| B23 | The runs and conditions folders lie outside the repository, by any name. | `core.check_outside` | `test_core.PathTest.test_paths_outside_repo` | `M23a` `M23b` |
| B24 | The gate fails on a mutant that survives, only breaks the code or does not apply, and on failing unchanged tests. | `check_gate.check_mutant`, `check_gate.main` | `test_gate.GateTest.test_gate_fails_on_an_inert_mutant` `test_gate.GateTest.test_gate_fails_on_a_mutant_that_only_breaks_the_code` `test_gate.GateTest.test_gate_fails_on_a_mutant_that_does_not_apply` `test_gate.GateTest.test_gate_fails_when_the_unchanged_tests_fail` | `M24a` `M24b` `M24c` `M24d` |
| B25 | The gate fails on a row without a test or a mutant, and on a listed test without a mutant. | `check_gate.check_table` | `test_gate.GateTest.test_gate_fails_on_a_row_without_a_mutant` `test_gate.GateTest.test_gate_fails_on_a_test_without_a_mutant` | `M25a` `M25b` |
