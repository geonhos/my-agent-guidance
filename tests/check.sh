#!/bin/sh
# Checks for the guidance repo (runs standalone, needs only sh, jq and optionally git): JSON files parse, the hook script passes bash -n
# (and shellcheck at error severity when installed), and its output is valid JSON
# with a non-empty additionalContext. Run from anywhere; exits non-zero on the first failure.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

fail() { echo "FAIL: $*" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || fail "jq is required"

for f in .claude-plugin/marketplace.json plugins/ko/.claude-plugin/plugin.json plugins/ko/hooks/hooks.json; do
  jq -e . "$f" >/dev/null 2>&1 || fail "$f does not parse as JSON"
  echo "ok: $f parses"
done

# Stable-names contract: marketplace my-agent-guidance, plugin ko, no manifest version.
[ "$(jq -r .name .claude-plugin/marketplace.json)" = "my-agent-guidance" ] || fail "marketplace name"
[ "$(jq -r '.plugins[0].name' .claude-plugin/marketplace.json)" = "ko" ] || fail "marketplace plugin name"
[ "$(jq -r .name plugins/ko/.claude-plugin/plugin.json)" = "ko" ] || fail "plugin name"
[ "$(jq 'has("version")' plugins/ko/.claude-plugin/plugin.json)" = "false" ] || fail "plugin.json must have no version"
[ "$(jq '.plugins[0] | has("version")' .claude-plugin/marketplace.json)" = "false" ] || fail "marketplace entry must have no version"
[ "$(jq -r '.plugins[0].source' .claude-plugin/marketplace.json)" = "./plugins/ko" ] || fail "marketplace plugin source"
[ -d "$(jq -r '.plugins[0].source' .claude-plugin/marketplace.json)" ] || fail "marketplace plugin source is not a directory"
echo "ok: stable names"

# SessionStart must fire on startup, resume, clear and compact; the command must run the hook script.
[ "$(jq -r '.hooks.SessionStart[0].matcher' plugins/ko/hooks/hooks.json)" = "startup|resume|clear|compact" ] || fail "hooks.json SessionStart matcher"
jq -r '.hooks.SessionStart[0].hooks[0].command' plugins/ko/hooks/hooks.json | grep -q 'hooks/session-start\.sh' || fail "hooks.json command does not run session-start.sh"
echo "ok: hooks.json"

hook=plugins/ko/hooks/session-start.sh
[ -x "$hook" ] || fail "$hook is not executable"
bash -n "$hook" || fail "bash -n $hook"
echo "ok: bash -n $hook"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -s bash -S error "$hook" tests/check.sh || fail "shellcheck"
  echo "ok: shellcheck"
else
  echo "skip: shellcheck not installed"
fi

out=$("$hook") || fail "$hook exited non-zero"
printf '%s' "$out" | jq -e '.hookSpecificOutput.hookEventName == "SessionStart" and (.hookSpecificOutput.additionalContext | length > 100)' >/dev/null \
  || fail "hook output is not SessionStart additionalContext JSON"
printf '%s' "$out" | jq -r .hookSpecificOutput.additionalContext | grep -q '(권장)' || fail "short form lost the (권장) marker"
printf '%s' "$out" | jq -r .hookSpecificOutput.additionalContext | grep -q 'ko:korean-writing' || fail "short form does not name ko:korean-writing"
echo "ok: hook output"

grep -q '^name: korean-writing$' plugins/ko/skills/korean-writing/SKILL.md || fail "skill name"
# Independence: this repository must not mention the tools that consume it. The deny regex is
# built from parts so that this script does not match itself and is scanned like every other file.
deny="har""ness|con""ductor|HARN""ESS_ROLE|Title""-ko"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  files=$(git ls-files)
else
  files=$(find . -path ./.git -prune -o -type f -print)
fi
hits=$(printf '%s\n' "$files" | while IFS= read -r f; do
  [ -f "$f" ] && grep -I -n -i -E "$deny" "$f" /dev/null || true
done)
[ -z "$hits" ] || { printf '%s\n' "$hits" >&2; fail "tracked files mention a consumer of this repository"; }
echo "ok: independence"
echo "PASS"
