---
name: code-changes
description: Rules for changing code. Load before writing, editing or reviewing code. They cover assumptions and questions before coding, a diff limited to what the request needs, and a check to loop on. Not needed for prose-only changes.
---

# Code change rules

Use these rules when you write, edit or review code. They favour caution over speed; for a trivial change (a typo, an obvious one-line fix), use judgment. If the repository's own instructions (AGENTS.md, CONTRIBUTING.md) or your agent role's instructions set a different rule, follow those instructions.

## Before coding
1. State the assumptions the change rests on.
2. If the request can be read more than one way, list the readings and ask which one is meant; do not pick one silently. If something is unclear, stop and name what is unclear.
3. If no one can answer a question in time, choose the reading that changes the least, and say which reading you chose and why.
4. If a simpler approach than the requested one exists, say so before you build the requested one.

## Keep it small
5. Write the least code that does what was asked: no feature, abstraction, option or error handling the task does not need. After writing, reread it. If the same behaviour fits in far fewer lines (50 instead of 200), rewrite it before you report. Would a senior engineer call it overcomplicated? If yes, simplify.

## Change only what the request needs
6. Do not change code, comments or formatting that the request does not need, even where you would write them differently. Do not reformat a file in which you change one place.
7. Match the style of the code around the change: naming, layout, error handling, test style.
8. Remove the imports, variables, functions and files that your change made unused.
9. Check before you finish: every changed line traces to the request.

## Define the check, then loop
10. Before coding, turn the request into a check you can run:
    - a bug fix → a test that reproduces the bug, then make it pass;
    - new validation → tests for invalid inputs, then make them pass;
    - a refactor → the tests pass before and after.
    Where the project has no tests, name the command or the output that shows the change works.
11. For a task with several steps, state a short plan, each step with its check: `1. <step> → verify: <check>`.
12. Run the check, fix, and run it again until it passes.
13. Before you say the work is done, fixed or passing, run its check after your last change and read the output. Report the command and its result; if it did not pass, say what failed.
14. Check the claim itself. For a bug fix, rerun the original failing command or input. For a sub-agent's work, read the diff, not its report. For a request with several parts, check each part.

## Review criteria
Check only the lines a change adds, edits or deletes. Report an item when:
- a changed line does not trace to the request (rules 6, 9). Examples: reformatting, a reworded comment, a renamed identifier, restructured code the task did not need;
- the change leaves an import, variable or function that it made unused (rule 8);
- new code does not follow the naming or layout of the code around it (rule 7).
For each item give `file:line`, a short quote and the rule number. Collect the items in one list and use the report shape the review asks for.

## Source
Adapted from CLAUDE.md in https://github.com/multica-ai/andrej-karpathy-skills (commit 2c60614) by Jiayuan Zhang, MIT License; derived from Andrej Karpathy's post https://x.com/karpathy/status/2015883857489522876. Rule 3, the second sentence of rule 6, the no-test fallback in rule 10, and the review criteria are this plugin's additions. Rules 13-14 are adapted from obra/superpowers 5.1.0 `verification-before-completion` (MIT). License notices: NOTICE at the plugin root.
