#!/bin/bash
# SessionStart hook of the coding plugin: print the short form of the code-changes rules as additionalContext JSON.
# Runs on macOS bash 3.2 (no jq, no bash 4 features). The full rules are in the code-changes skill.
# Keep the text below free of apostrophes: bash 3.2 cannot parse one inside $(cat <<'EOF' ...) and the hook then prints nothing.
set -eu

text=$(cat <<'EOF'
Coding rules (from Karpathy-inspired guidelines, see the skill for source and license). Before a non-trivial code change or a code review, load the `coding:code-changes` skill (Skill tool). For a trivial change, use judgment. Repository or agent-role instructions win where they differ.
- Before coding, state the assumptions the change rests on. If the request reads two ways, ask; do not pick silently. If no one can answer, say which reading you chose. If a simpler approach exists, say so.
- No feature, abstraction, option or error handling the task does not need.
- Change only what the request needs: no edits to unrelated code, comments or formatting; match the existing style. Every changed line traces to the request.
- Remove what your change made unused.
- Define the check first (a test, a command, an output), then loop until it passes. Claim done only from output you ran in this session.
EOF
)

# JSON-escape: backslash, double quote, then join lines with \n.
escaped=$(printf '%s\n' "$text" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN { ORS = "" } { if (NR > 1) print "\\n"; print }')

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$escaped"
