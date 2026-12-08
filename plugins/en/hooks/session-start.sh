#!/bin/bash
# SessionStart hook of the en plugin: print the English short form as additionalContext JSON.
# Runs on macOS bash 3.2 (no jq, no bash 4 features). The full rules are in the english-writing skill.
set -eu

text=$(cat <<'EOF'
English text (code comments, commits, PR titles, prompts, briefs, reports, docs). Before writing an agent prompt, a brief, a report or an English document, load the `en:english-writing` skill (Skill tool). It has the detail and the review criteria. Instructions that the repository itself sets win where they differ.
- One point per sentence, at most 25 words unless a path or a command makes it longer. Conclusion first.
- Active voice, present tense; name who acts, never an actor the source does not name.
- When you shorten or rewrite, keep every fact, number, condition and qualifier; add nothing.
- Numbers, names and file:line instead of "many", "soon", "various", "etc.". One term per thing.
- No filler or stock phrases ("Great question", "Let's dive in", "seamless", "robust"), no closing pleasantries, no emoji.
EOF
)

# JSON-escape: backslash, double quote, then join lines with \n.
escaped=$(printf '%s\n' "$text" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN { ORS = "" } { if (NR > 1) print "\\n"; print }')

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$escaped"
