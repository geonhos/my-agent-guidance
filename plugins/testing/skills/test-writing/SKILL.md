---
name: test-writing
description: Rules for writing, changing and running tests. Load before adding, editing or reviewing a test, before choosing which tests to run, and when a test fails or is flaky. They cover what a test asserts, which tests to write, test doubles, determinism, failures and flaky tests.
---

# Test rules

Use these rules when you write, change, run or review tests. They aim at tests that catch every regression in the requested behaviour, with as few tests and as little run time as that takes. Where quality and speed conflict, each rule says which one wins. If the repository's own instructions or your agent role's instructions set a different test convention, follow those instructions.

## What a test asserts
1. Assert the behaviour that the request or the public contract defines: return values, errors, and state a caller can observe. Call the code through its public interface, the way its callers do. Do not assert private state, internal calls or a copy of the implementation's logic. Exception: rule 9.
2. Write the expected value as a literal or a fixed example. Do not compute it with the code under test or with loops and conditions in the test.
3. Name each test after the behaviour it checks. Keep each test readable on its own. Setup that the assertion depends on stays in the test; only other setup goes into a helper.

## Which tests to write
4. Write one test for each behaviour the change adds or changes. Add one for each boundary or error case that the request names or a caller can observe. Put input variants of one behaviour in one table-driven test unless the surrounding tests use another style.
5. Do not write a test per method or per branch, and do not aim at a coverage number. Leave out tests of trivial accessors, of library or framework behaviour, of generated code, and of private helpers that the public tests already exercise.
6. Write the smallest test that can fail on the problem: one process, no network, no disk, no sleep. Add an integration or end-to-end test only when no smaller test can fail on the behaviour. That is the case when it lives in the connection between parts: configuration, a query, serialization, a wire format.
7. A bug fix includes a test that fails on the bug. Run it before the fix and check that it fails for the bug's reason, not for a typo or a missing import. Each new test for new behaviour must fail once: before the code exists, or against a deliberately wrong expected value.

## Test doubles
8. Use the real dependency when it is fast, deterministic and needs no outside setup. Otherwise prefer a fake (a working, simplified implementation) to a stub or a mock. Always replace the network and remote services, the clock, randomness, slow or paid systems, and side effects that cannot be undone (mail, payments).
9. Assert calls on a mock only when the calls are the behaviour. Either their number or order changes the result (a cache that saves a call), or the call is the only effect the test can see. Never assert only that a mock returns what the test told it to return.
10. Do not add a method, flag or branch to production code only for tests. Exception: a parameter that injects a dependency (clock, random source, client), which production callers can use too.

## Speed and determinism
11. A test gives the same result on every run, in any order, alone or in parallel. Fix the clock, and seed randomness and print the seed on failure. Use no real network. Each test creates and removes its own data (a temporary directory, its own records) instead of sharing state.
12. Never wait with a fixed sleep. Wait for the event: a callback, or polling with a timeout.

## Running tests
13. During the edit loop, run only the tests that cover the code you change: one test, one file or one package. Use the runner's filter, and stop at the first failure where the runner allows it.
14. Before you report the work as done, run the full suite once. If the repository defines a check command for a change (CI configuration, contributing guide), run that instead. If the repository marks part of the suite as slow or CI-only, you may skip that part; say in the report which part you skipped. Report the command and its result.

## When a test fails
15. Treat a failing test as a finding about the code, and fix the code. Change the test only when the request changes the behaviour it asserts; say so in your report. If you believe the test is wrong for another reason, do not change it. Stop and report the test, the failure output and why you think it is wrong. Also name any written source it contradicts (a specification or a repository document).
16. Never delete, skip or weaken a test to make it pass. Weakening includes a looser assertion, a wider tolerance, a caught exception, and code that special-cases the test's input. If you cannot make the test pass, stop and report the failure with its output.
17. A failure in a test your change does not touch is still a failure. Before you call it unrelated, show that the test does not reach the code you changed, or that it fails on the unchanged code too. Check the unchanged code in a separate worktree at the base commit, or read the base branch's CI result.

## Flaky tests
18. A test that fails and then passes on a rerun with no change is flaky. Rerun a failed test at most once to find this out. Do not rerun until it passes, and do not count a pass on a rerun as a pass.
19. Record a flaky test at once, where the repository tracks such items: the test name, the failure output, and the seed or order if known. If your change touches the code the test covers, find and fix the cause in this change. Otherwise continue, and name the flaky test in your report.

## Review criteria
Check only the lines a change adds, edits or deletes. Report an item when:
- a test asserts private state, internal calls or an expected value computed by logic (rules 1, 2, 9);
- a changed behaviour or a bug fix has no test (rules 4, 7);
- a test is deleted, skipped, loosened or otherwise changed, and the request does not change that behaviour (rules 15, 16);
- a test uses a fixed sleep, the real clock, unseeded randomness, the real network or shared state (rules 11, 12);
- a mock replaces a dependency that is fast and deterministic (rule 8), or production code gains code used only by tests (rule 10).
For each item give `file:line`, a short quote and the rule number. Collect the items in one list and use the report shape the review asks for.

## Sources
Based on "Test Desiderata" by Kent Beck (https://testdesiderata.com/) and on "Software Engineering at Google" (O'Reilly, 2020), chapters 11-13 and 23 (https://abseil.io/resources/swe-book). Also based on Martin Fowler, "Eradicating Non-Determinism in Tests" (https://martinfowler.com/articles/nonDeterminism.html) and "Mocks Aren't Stubs" (https://martinfowler.com/articles/mocksArentStubs.html). The wording is this plugin's own.
