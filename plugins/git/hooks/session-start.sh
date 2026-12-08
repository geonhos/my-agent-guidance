#!/bin/bash
# SessionStart hook of the git plugin: print the Git and GitHub short form as additionalContext JSON.
# Runs on macOS bash 3.2 (no jq, no bash 4 features). The full rules are in the git-workflow skill.
# The hook text must not contain an apostrophe: bash 3.2 fails to parse it inside $(cat <<'EOF' ...) and the hook then prints nothing.
set -eu

text=$(cat <<'EOF'
Git and GitHub conventions. Before creating an issue, a pull request, a commit or a comment, or labelling or merging, load the `git:git-workflow` skill (Skill tool). Instructions that the repository itself sets win where they differ.
- Every requested change has an issue. Branch `feat|fix|docs/<issue#>-<slug>`.
- Commits and PR titles: Conventional Commits in English, `type(scope): subject`, imperative.
- PR body: `## Summary`, `## Test plan`, then `Fixes #N` (`Refs #N` when the PR does not close the issue). Squash merge, only when a person says so.
- Label `needs-user` on an issue a person must read or act on; `follow-up` on an item found while working that this PR cannot absorb.
EOF
)

# JSON-escape: backslash, double quote, then join lines with \n.
escaped=$(printf '%s\n' "$text" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN { ORS = "" } { if (NR > 1) print "\\n"; print }')

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$escaped"
