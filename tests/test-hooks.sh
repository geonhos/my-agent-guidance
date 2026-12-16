#!/bin/bash
# Check every SessionStart hook, hooks.json and marketplace source folder, that each plugin outside no_hook has a hook,
# and the frontmatter of every SKILL.md. Exit non-zero if any check fails.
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

# Takes a hooks.json path. Accepts only the command "${CLAUDE_PLUGIN_ROOT}/hooks/session-start.sh", run by SessionStart groups
# of which at least one matches startup. The file must be executable under that exact name.
check_manifest='
import json, os, re, sys
root = os.path.dirname(os.path.dirname(sys.argv[1]))
command = "\"${CLAUDE_PLUGIN_ROOT}/hooks/session-start.sh\""
with open(sys.argv[1], encoding="utf-8") as f:
    events = json.load(f)["hooks"]
entries = [entry for groups in events.values() for group in groups for entry in group["hooks"]]
if not entries:
    sys.exit("no command is named")
for entry in entries:
    if entry["type"] != "command":
        sys.exit("hook type is not command: %r" % (entry["type"],))
    # Byte-exact: rejects a case-only difference, a ../ path and any other script.
    if entry["command"] != command:
        sys.exit("command is not %s: %r" % (command, entry["command"]))
target = os.path.join(root, "hooks", "session-start.sh")
# The listing has the names on disk: isfile alone ignores case on the default macOS file system.
if "session-start.sh" not in os.listdir(os.path.join(root, "hooks")) or not os.access(target, os.X_OK):
    sys.exit("command is not an executable file: " + target)
groups = events.get("SessionStart", [])
matchers = [group.get("matcher", "") for group in groups if any(entry["command"] == command for entry in group["hooks"])]
if not matchers:
    sys.exit("no SessionStart group runs " + command)
# Every entry names the command, so any entry under another event runs the script there.
for event, others in events.items():
    if event != "SessionStart" and any(group["hooks"] for group in others):
        sys.exit("only SessionStart may run %s, but event %r runs it too" % (command, event))
# Matcher forms from https://code.claude.com/docs/en/hooks (Matcher patterns, SessionStart).
sources = {"startup", "resume", "clear", "compact", "fork"}
starts = False
for matcher in matchers:
    if not isinstance(matcher, str):
        sys.exit("SessionStart matcher is not a string: %r" % (matcher,))
    if matcher in ("", "*"):
        starts = True
        continue
    names = {name.strip() for name in re.split(r"[|,]", matcher)}
    if not re.fullmatch(r"[A-Za-z0-9_ ,|-]+", matcher) or not names <= sources:
        sys.exit("SessionStart matcher is not a list of %s: %r" % ("|".join(sorted(sources)), matcher))
    starts = starts or "startup" in names
if not starts:
    sys.exit("no SessionStart matcher includes startup: %r" % (matchers,))
'

check_sources='
import json, os, sys
with open(".claude-plugin/marketplace.json", encoding="utf-8") as f:
    plugins = json.load(f)["plugins"]
if not isinstance(plugins, list) or not plugins:
    sys.exit("plugins is not a non-empty list")
# Plugins with no SessionStart hook by design. Every other plugin must have one.
no_hook = {"docs"}
for plugin in plugins:
    if not isinstance(plugin.get("name"), str):
        sys.exit("a plugin has no name string: %r" % (plugin,))
names = [plugin["name"] for plugin in plugins]
if not no_hook <= set(names):
    sys.exit("no_hook names a plugin that is not in the marketplace: %r" % sorted(no_hook - set(names)))
for plugin in plugins:
    source = plugin["source"]
    # The hook loops glob plugins/*/hooks only. The listing also rejects a name with a slash, .. or another case.
    allowed = ("./plugins/%s" % plugin["name"], "./plugins/%s/" % plugin["name"])
    if not (source in allowed and plugin["name"] in os.listdir("plugins") and os.path.isdir(source)):
        sys.exit("source of %s is not an existing %s folder: %r" % (plugin["name"], allowed[0], source))
    if "hooks" in plugin:
        sys.exit("%s has hooks in .claude-plugin/marketplace.json: hooks belong in hooks/hooks.json" % (plugin["name"],))
    manifest = os.path.join(source, ".claude-plugin", "plugin.json")
    if os.path.exists(manifest):
        with open(manifest, encoding="utf-8") as f:
            if "hooks" in json.load(f):
                sys.exit("%s has hooks in .claude-plugin/plugin.json: hooks belong in hooks/hooks.json" % (plugin["name"],))
    # The listings have the names on disk: isdir and isfile alone ignore case on the default macOS file system.
    has_hooks = "hooks" in os.listdir(source)
    if plugin["name"] in no_hook:
        # Any case: the default macOS file system opens Hooks as hooks.
        if any(entry.lower() == "hooks" for entry in os.listdir(source)):
            sys.exit("%s has a hooks folder, but no_hook lists it" % (plugin["name"],))
    elif os.path.islink(os.path.join(source, "hooks")):
        sys.exit("%s has a symlink as its hooks folder: %s" % (plugin["name"], source))
    elif not (has_hooks and os.path.isdir(os.path.join(source, "hooks"))
              and {"hooks.json", "session-start.sh"} <= set(os.listdir(os.path.join(source, "hooks")))):
        sys.exit("%s has no hooks/hooks.json and hooks/session-start.sh: %s" % (plugin["name"], source))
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
  manifest=${hook%/*}/hooks.json
  # The *.json glob lists the names on disk: -f alone ignores case on the default macOS file system.
  [ -f "$manifest" ] && printf '%s\n' plugins/*/hooks/*.json | grep -qxF "$manifest" ||
    fail "$hook: no $manifest runs it"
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

# Sets $value to the text of $1 without its leading and trailing spaces.
skill_value() {
  value=$1
  while :; do case $value in ' '*) value=${value# } ;; *) break ;; esac; done
  while :; do case $value in *' ') value=${value% } ;; *) break ;; esac; done
}

# Takes a SKILL.md path and its folder name. The frontmatter is line 2 up to the first line that is exactly ---.
# A name: or description: line is the key and a colon alone, or the key, a colon and a space, then the value.
# The value is the text after the colon without its leading and trailing spaces.
# A value is quoted when it starts and ends with the same quote character, " or ', and has two or more characters.
check_skill() {
  file=$1
  folder=$2
  lineno=0
  closed=0
  names=0
  descs=0
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    if [ "$lineno" -eq 1 ]; then
      [ "$line" = '---' ] || { fail "$file: line 1 is not exactly ---"; return; }
      continue
    fi
    if [ "$line" = '---' ]; then
      closed=1
      break
    fi
    case $line in
      'name:' | 'name: '*)
        names=$((names + 1))
        skill_value "${line#name:}"
        name=$value
        ;;
      'description:' | 'description: '*)
        descs=$((descs + 1))
        desc_rest=${line#description:}
        skill_value "$desc_rest"
        desc=$value
        ;;
    esac
  done <"$file"
  [ "$closed" -eq 1 ] || fail "$file: the frontmatter has no closing --- line"
  [ "$names" -eq 1 ] || fail "$file: expected one name: line, found $names"
  [ "$descs" -eq 1 ] || fail "$file: expected one description: line, found $descs"
  if [ "$names" -eq 1 ] && [ "$name" != "$folder" ]; then
    fail "$file: name: $name is not the folder name $folder"
  fi
  if [ "$descs" -eq 1 ]; then
    quoted=0
    inner=$desc
    case $desc in
      '"'*'"' | "'"*"'") quoted=1; inner=${desc#?}; inner=${inner%?} ;;
    esac
    if [ -z "$inner" ]; then
      fail "$file: description is empty"
    fi
    # Characters, not bytes: dropping the UTF-8 continuation bytes leaves one byte per character.
    chars=$(printf '%s' "$inner" | LC_ALL=C tr -d '\200-\277' | wc -c)
    [ "$((chars))" -le 1024 ] || fail "$file: description has $((chars)) characters, the limit is 1024"
    # The ': ' is searched in the text as written, so a trailing space after a colon counts.
    case $desc_rest in
      *': '*) [ "$quoted" -eq 1 ] || fail "$file: description contains ': ' and is not wrapped in matching quotes" ;;
    esac
  fi
}

# Takes a skill folder. Checks its SKILL.md, or fails when the folder has none.
check_skill_dir() {
  dir=${1%/}
  # The glob lists the names on disk: -f alone ignores case on the default macOS file system.
  has_skill=0
  for entry in "$dir"/*; do
    [ "${entry##*/}" = "SKILL.md" ] && [ -f "$entry" ] && has_skill=1
  done
  if [ "$has_skill" -eq 1 ]; then
    skills=$((skills + 1))
    check_skill "$dir/SKILL.md" "${dir##*/}"
  else
    fail "$dir: no SKILL.md"
  fi
}

# Self-test of the frontmatter check. Each broken input must fail with the message part given with it, and each valid input must not fail.
# check_skill_dir runs in a subshell, so its failures and counters do not reach the real run.
selftest_root=$(mktemp -d) || exit 1
trap 'rm -rf "$selftest_root"' EXIT
selftest_n=0
skills=0

# Takes a label, a message part ('' for a valid input) and a skill folder. The folder name is the one the check compares with name:.
selftest_check() {
  out=$(check_skill_dir "$3" 2>&1)
  if [ -z "$2" ]; then
    case $out in *FAIL*) fail "self-test: the check rejected the valid input '$1': $out" ;; esac
  else
    case $out in
      *"$2"*) ;;
      *) fail "self-test: the check did not reject '$1' with '$2': got '$out'" ;;
    esac
  fi
}

# Takes a label, a message part, and the lines of a SKILL.md. A closing --- line follows them unless the label starts with "unclosed".
# The folder is named demo, or selftest_dir when that is set.
selftest_skill() {
  selftest_n=$((selftest_n + 1))
  label=$1
  part=$2
  shift 2
  mkdir -p "$selftest_root/$selftest_n/${selftest_dir-demo}"
  {
    for line in "$@"; do printf '%s\n' "$line"; done
    case $label in unclosed*) ;; *) printf '%s\n' '---' 'body' ;; esac
  } >"$selftest_root/$selftest_n/${selftest_dir-demo}/SKILL.md"
  selftest_check "$label" "$part" "$selftest_root/$selftest_n/${selftest_dir-demo}"
}

# Takes a label, a message part and the exact content of a SKILL.md, written without adding a final newline.
selftest_raw() {
  selftest_n=$((selftest_n + 1))
  mkdir -p "$selftest_root/$selftest_n/demo"
  printf '%s' "$3" >"$selftest_root/$selftest_n/demo/SKILL.md"
  selftest_check "$1" "$2" "$selftest_root/$selftest_n/demo"
}

# Takes a label and the file name to put in an otherwise empty folder ('' for none, a name ending in / for a folder). The check must report a missing SKILL.md.
selftest_folder() {
  selftest_n=$((selftest_n + 1))
  mkdir -p "$selftest_root/$selftest_n/demo"
  case $2 in
    '') ;;
    */) mkdir -p "$selftest_root/$selftest_n/demo/$2" ;;
    *) printf '%s\n' '---' 'name: demo' 'description: Rules for a demo.' '---' >"$selftest_root/$selftest_n/demo/$2" ;;
  esac
  selftest_check "$1" 'no SKILL.md' "$selftest_root/$selftest_n/demo"
}

ascii1024=$(head -c 1024 /dev/zero | tr '\0' 'a')
korean1024=
i=0
while [ "$i" -lt 1024 ]; do korean1024="${korean1024}가"; i=$((i + 1)); done
korean1025="${korean1024}가"
inverted1024=
i=0
while [ "$i" -lt 1024 ]; do inverted1024="${inverted1024}¿"; i=$((i + 1)); done
del1025="${ascii1024}$(printf '\177')"

selftest_skill 'valid, plain' '' --- 'name: demo' 'description: Rules for a demo.'
selftest_skill 'valid, double-quoted with a colon and a space' '' --- 'name: demo' 'description: "Rules: for a demo."'
selftest_skill 'valid, single-quoted with a colon and a space' '' --- 'name: demo' "description: 'Rules: for a demo.'"
selftest_skill 'valid, spaces before a quoted value' '' --- 'name: demo' 'description:   "Rules: for a demo."'
selftest_skill 'valid, 1024 characters' '' --- 'name: demo' "description: $ascii1024"
selftest_skill 'valid, 1024 multibyte characters' '' --- 'name: demo' "description: $korean1024"
selftest_skill 'valid, 1024 characters inside quotes' '' --- 'name: demo' "description: \"$ascii1024\""
selftest_skill 'valid, 1024 characters whose last byte is 0xBF' '' --- 'name: demo' "description: $inverted1024"
selftest_skill 'valid, trailing spaces after the values' '' --- 'name: demo  ' 'description: Rules for a demo.  '
selftest_skill 'valid, trailing spaces after a quoted value' '' --- 'name: demo' 'description: "Rules: for a demo."  '
selftest_skill 'valid, a colon without a space' '' --- 'name: demo' 'description: Rules a:b for a demo.'
selftest_skill 'valid, a lone quote character is a plain value' '' --- 'name: demo' 'description: "'
selftest_skill 'valid, a quoted description that contains name: ' '' --- 'name: demo' 'description: "Sets name: here"'
selftest_skill 'valid, keys that end with name: or description:' '' --- 'name: demo' 'username:' 'username: x' 'my_description: y' 'my_description:' 'description: Rules for a demo.'
selftest_skill 'valid, other keys that start with name or description' '' --- 'name: demo' 'names: x' 'description: Rules for a demo.' 'description_long: y'
selftest_skill 'valid, lines after the closing --- are not frontmatter' '' --- 'name: demo' 'description: Rules for a demo.' --- 'name: other' 'description: One: two' ---
selftest_dir='my skill' selftest_skill 'valid, a folder name with a space' '' --- 'name: my skill' 'description: Rules for a demo.'
selftest_raw 'valid, no final newline' '' '---
name: demo
description: Rules for a demo.
---'
selftest_skill 'line 1 is not ---' 'line 1 is not exactly ---' 'name: demo' 'description: Rules for a demo.' ---
selftest_skill 'line 1 is ---- ' 'line 1 is not exactly ---' ---- 'name: demo' 'description: Rules for a demo.'
selftest_skill 'line 1 is --- with a trailing space' 'line 1 is not exactly ---' '--- ' 'name: demo' 'description: Rules for a demo.'
selftest_skill 'unclosed frontmatter' 'no closing ---' --- 'name: demo' 'description: Rules for a demo.'
selftest_skill 'unclosed, the only candidate closing line is ----' 'no closing ---' --- 'name: demo' 'description: Rules for a demo.' ----
selftest_skill 'unclosed, the only candidate closing line is --- with a trailing space' 'no closing ---' --- 'name: demo' 'description: Rules for a demo.' '--- '
selftest_raw 'unclosed, a closing --- with no final newline is missing' 'no closing ---' '---
name: demo
description: Rules for a demo.
--'
selftest_skill 'no name' 'expected one name: line, found 0' --- 'description: Rules for a demo.'
selftest_skill 'two names' 'expected one name: line, found 2' --- 'name: demo' 'name: demo' 'description: Rules for a demo.'
selftest_skill 'name without a space after the colon' 'expected one name: line, found 0' --- 'name:demo' 'description: Rules for a demo.'
selftest_skill 'empty name' 'name:  is not the folder name' --- 'name:' 'description: Rules for a demo.'
selftest_skill 'name differs from the folder name in case' 'is not the folder name' --- 'name: Demo' 'description: Rules for a demo.'
selftest_skill 'name is another word' 'is not the folder name' --- 'name: other' 'description: Rules for a demo.'
selftest_skill 'name continues the folder name' 'is not the folder name' --- 'name: demox' 'description: Rules for a demo.'
selftest_skill 'name differs from the folder name in the last character' 'is not the folder name' --- 'name: demp' 'description: Rules for a demo.'
selftest_skill 'name has a backslash' 'is not the folder name' --- 'name: de\mo' 'description: Rules for a demo.'
selftest_skill 'name is a prefix of the folder name' 'is not the folder name' --- 'name: dem' 'description: Rules for a demo.'
selftest_skill 'no description' 'expected one description: line, found 0' --- 'name: demo'
selftest_skill 'description without a space after the colon' 'expected one description: line, found 0' --- 'name: demo' 'description:x'
selftest_skill 'two descriptions' 'expected one description: line, found 2' --- 'name: demo' 'description: One.' 'description: Two.'
selftest_skill 'empty description' 'description is empty' --- 'name: demo' 'description:'
selftest_skill 'empty double-quoted description' 'description is empty' --- 'name: demo' 'description: ""'
selftest_skill 'empty single-quoted description' 'description is empty' --- 'name: demo' "description: ''"
selftest_skill 'description over 1024 characters' 'description has 1025 characters' --- 'name: demo' "description: ${ascii1024}a"
selftest_skill 'description over 1024 multibyte characters' 'description has 1025 characters' --- 'name: demo' "description: ${korean1025}"
selftest_skill 'description over 1024 characters, the last one is DEL' 'description has 1025 characters' --- 'name: demo' "description: $del1025"
selftest_skill 'plain description with a colon and a space' "contains ': '" --- 'name: demo' 'description: Rules: for a demo.'
selftest_skill 'colon and a trailing space' "contains ': '" --- 'name: demo' 'description: Rules for a demo: '
selftest_skill 'opening quote only' "contains ': '" --- 'name: demo' 'description: "Rules: for a demo.'
selftest_skill 'mismatched quotes' "contains ': '" --- 'name: demo' "description: \"Rules: for a demo.'"
selftest_skill 'mismatched quotes, single then double' "contains ': '" --- 'name: demo' "description: 'Rules: for a demo.\""
selftest_skill 'closing quote only' "contains ': '" --- 'name: demo' 'description: Rules: for a demo."'
selftest_skill 'a lone quote character with a colon and a space' "contains ': '" --- 'name: demo' 'description: Rules: "'
selftest_folder 'a folder without SKILL.md' ''
selftest_folder 'a folder with skill.md in lower case' skill.md
selftest_folder 'a folder with SKILL.md.bak' SKILL.md.bak
selftest_folder 'a folder with README-SKILL.md' README-SKILL.md
selftest_folder 'a folder whose SKILL.md is a directory' SKILL.md/

skills=0
for dir in plugins/*/skills/*/; do
  [ -d "$dir" ] || continue
  before=$failures
  check_skill_dir "$dir"
  [ "$failures" -ne "$before" ] || echo "ok ${dir%/}/SKILL.md"
done
[ "$skills" -gt 0 ] || fail "no plugins/*/skills/*/SKILL.md found"

if [ "$failures" -gt 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "all checks passed ($hooks hooks, $skills skills)"
