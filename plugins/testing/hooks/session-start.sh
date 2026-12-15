#!/bin/bash
# SessionStart hook of the testing plugin: print the short form of the test-writing rules and the debugging bullet as additionalContext JSON.
# Runs on macOS bash 3.2 (no jq, no bash 4 features). The full rules are in the test-writing and debugging skills.
# Keep the text below free of apostrophes: bash 3.2 cannot parse one inside $(cat <<'EOF' ...) and the hook then prints nothing.
set -eu

text=$(cat <<'EOF'
Testing rules. Load the `testing:test-writing` skill (Skill tool) before writing, changing or reviewing a test. Load it also before choosing which tests to run, and when a test fails or is flaky. Repository or agent-role instructions win where they differ.
- Test the requested behaviour through the public interface. Write one test per behaviour and per observable boundary or error case, not one per method or branch.
- Run the test of a bug fix before the fix; check that it fails because of the bug.
- When a test fails, fix the code. Never delete, skip or weaken a test to make it pass; change it only when the request changes the behaviour it asserts.
- A test that fails and then passes on a rerun with no change is flaky: record it; do not rerun until green.
- In the edit loop, run the tests for the changed code. Before finishing, run the full suite or the repository check command once.
- For a bug, a failing command or unexpected behaviour, load the `testing:debugging` skill: find the cause before any fix.
EOF
)

# JSON-escape: backslash, double quote, then join lines with \n.
escaped=$(printf '%s\n' "$text" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN { ORS = "" } { if (NR > 1) print "\\n"; print }')

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$escaped"
