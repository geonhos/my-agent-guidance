#!/bin/bash
# SessionStart hook of the ko plugin: print the Korean short form as additionalContext JSON.
# Runs on macOS bash 3.2 (no jq, no bash 4 features). The full rules are in the korean-writing skill.
# The hook text must not contain an apostrophe: bash 3.2 fails to parse it inside $(cat <<'EOF' ...) and the hook then prints nothing.
set -eu

text=$(cat <<'EOF'
Korean text for the user (replies, questions, issues, PR bodies, documents; the assistant writes them). Before writing an issue, a PR body or a Korean document, load the `ko:korean-writing` skill (Skill tool). It has the detail, the examples and the fixed-token rule. Repository or agent-role instructions win where they differ.
- 합니다체: ask "~합니까?" or "~할까요?", request "~해 주십시오". Keep code, commands, file names and product or tool names (Android, Git, GitHub) as they are.
- Questions: use the multiple-choice tool if the session has one. Else one numbered list at the end of the reply, with lettered options, so the user can answer "1A 2B". In both forms, put the recommended option first with "(권장)". Do not ask about a detail the files or a common default settle; settle it and say what you chose. A request that reads two ways is not such a detail: ask. If the user asks back without choosing, answer, then ask only what is still open the same way; with a tool, do not list options as text.
- Conclusion first, one point per sentence; split a sentence longer than 60 characters. When you split or rewrite, keep every fact, number and conditional and add nothing the source does not say. No stock phrases or filler.
- Active sentences. The subject is whoever does the action in the source: name the person or program that acts, leave a rule or a file as the subject when the source describes it, and never put in an actor the source does not name. Do not drop the subject, the object or particles.
- No chain of three or more nouns unless it contains a proper name, a code, command or file name or a product or tool name: use particles and verbs. Do not write "~에 대한", "~에 의해", "~을 통해", "~을 진행/수행하다".
- One term per thing. Numbers and names instead of "많은", "곧", "등".
EOF
)

# JSON-escape: backslash, double quote, then join lines with \n.
escaped=$(printf '%s\n' "$text" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN { ORS = "" } { if (NR > 1) print "\\n"; print }')

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$escaped"
