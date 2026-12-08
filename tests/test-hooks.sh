#!/bin/bash
# Check every SessionStart hook, hooks.json and marketplace source folder. Exit non-zero if any check fails.
# Run with /bin/bash: the hooks must work on the bash 3.2 of macOS. Needs python3 to parse JSON.
set -u

cd "$(dirname "$0")/.." || exit 1

if ! python3 -c 'import json'; then
  echo "FAIL python3 cannot run, so no check ran" >&2
  exit 1
fi

# Reads hook stdout, checks it, and prints each backticked plugin:skill reference.
# A reference without backticks stays unchecked: free text gives false matches.
check_output='
import json, re, sys
output = json.loads(sys.stdin.buffer.read().decode("utf-8"))["hookSpecificOutput"]
if output["hookEventName"] != "SessionStart":
    sys.exit("hookEventName is not SessionStart")
context = output["additionalContext"]
if not isinstance(context, str) or not context.strip():
    sys.exit("additionalContext is empty or not a string")
refs = re.findall(r"`([A-Za-z0-9_-]+:[A-Za-z0-9_-]+)`", context)
if not refs:
    sys.exit("additionalContext has no backticked plugin:skill reference")
print("\n".join(refs))
'

# Takes a hooks.json path. Accepts only a quoted ${CLAUDE_PLUGIN_ROOT}/<path> command that names an executable file.
check_manifest='
import json, os, re, sys
root = os.path.dirname(os.path.dirname(sys.argv[1]))
with open(sys.argv[1], encoding="utf-8") as f:
    events = json.load(f)["hooks"]
entries = [entry for groups in events.values() for group in groups for entry in group["hooks"]]
if not entries:
    sys.exit("no command is named")
for entry in entries:
    if entry["type"] != "command":
        sys.exit("hook type is not command: %r" % (entry["type"],))
    match = re.fullmatch(r"\"\$\{CLAUDE_PLUGIN_ROOT\}/([A-Za-z0-9_./-]+)\"", entry["command"])
    if not match:
        sys.exit("command is not a quoted ${CLAUDE_PLUGIN_ROOT} path: %r" % (entry["command"],))
    target = os.path.join(root, match.group(1))
    if not (os.path.isfile(target) and os.access(target, os.X_OK)):
        sys.exit("command is not an executable file: " + target)
'

check_sources='
import json, os, sys
with open(".claude-plugin/marketplace.json", encoding="utf-8") as f:
    plugins = json.load(f)["plugins"]
if not isinstance(plugins, list) or not plugins:
    sys.exit("plugins is not a non-empty list")
for plugin in plugins:
    source = plugin["source"]
    if not (isinstance(source, str) and source.startswith("./") and os.path.isdir(source)):
        sys.exit("source is not an existing ./ folder: %r" % (source,))
'

failures=0
fail() {
  echo "FAIL $1" >&2
  failures=$((failures + 1))
}

hooks=0
for hook in plugins/*/hooks/session-start.sh; do
  # Without a match the pattern itself is the only word.
  [ -e "$hook" ] || [ -L "$hook" ] || continue
  hooks=$((hooks + 1))
  before=$failures

  [ -x "$hook" ] || fail "$hook: not executable"
  # hooks.json executes the file, so line 1 picks the interpreter.
  [ "$(head -n 1 "$hook")" = '#!/bin/bash' ] || fail "$hook: line 1 is not #!/bin/bash"
  if ! out=$(/bin/bash "$hook" </dev/null); then
    fail "$hook: exited non-zero"
  elif ! refs=$(printf '%s' "$out" | python3 -c "$check_output"); then
    fail "$hook: invalid output"
  else
    for ref in $refs; do
      skill_file="plugins/${ref%%:*}/skills/${ref#*:}/SKILL.md"
      # The glob lists the names on disk: -f alone ignores case on the default macOS file system.
      [ -f "$skill_file" ] && printf '%s\n' plugins/*/skills/*/SKILL.md | grep -qxF "$skill_file" ||
        fail "$hook: $ref has no $skill_file"
    done
  fi

  [ "$failures" -ne "$before" ] || echo "ok $hook"
done
[ "$hooks" -gt 0 ] || fail "no plugins/*/hooks/session-start.sh found"

manifests=0
for manifest in plugins/*/hooks/hooks.json; do
  [ -e "$manifest" ] || [ -L "$manifest" ] || continue
  manifests=$((manifests + 1))
  if python3 -c "$check_manifest" "$manifest"; then
    echo "ok $manifest"
  else
    fail "$manifest: check failed"
  fi
done
[ "$manifests" -gt 0 ] || fail "no plugins/*/hooks/hooks.json found"

if python3 -c "$check_sources"; then
  echo "ok .claude-plugin/marketplace.json sources"
else
  fail ".claude-plugin/marketplace.json: source check failed"
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "all checks passed ($hooks hooks)"
