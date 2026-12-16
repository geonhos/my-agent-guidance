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

# The helpers below read and shrink the global ns_r, so a pattern is matched against the whole value, never a prefix.
# Drops at most $2 leading digits from ns_r. Returns 1 when fewer than $1 were there.
ns_eat_count() {
  ns_n=0
  while [ "$ns_n" -lt "$2" ]; do
    case $ns_r in [0-9]*) ns_r=${ns_r#?}; ns_n=$((ns_n + 1)) ;; *) break ;; esac
  done
  [ "$ns_n" -ge "$1" ]
}

# Drops a leading digit run, where _ may follow the first digit, from ns_r. Returns 1 when ns_r does not start with a digit.
ns_eat_num() {
  case $ns_r in [0-9]*) ;; *) return 1 ;; esac
  while :; do
    case $ns_r in [0-9_]*) ns_r=${ns_r#?} ;; *) break ;; esac
  done
}

# Drops the leading character when it matches the glob $1. Returns 1 otherwise.
ns_eat_char() {
  case $ns_r in
    $1*) ns_r=${ns_r#?}; return 0 ;;
  esac
  return 1
}

# Takes a lower-case value. Succeeds when the whole value is an integer, a float or a sexagesimal number in YAML 1.1 or 1.2.
is_number() {
  ns_r=$1
  case $ns_r in [-+]*) ns_r=${ns_r#?} ;; esac
  case $ns_r in
    0x*) ns_r=${ns_r#0x}; case $ns_r in '' | *[!0-9a-f_]*) return 1 ;; *[0-9a-f]*) return 0 ;; esac; return 1 ;;
    0o*) ns_r=${ns_r#0o}; case $ns_r in '' | *[!0-7_]*) return 1 ;; *[0-7]*) return 0 ;; esac; return 1 ;;
    0b*) ns_r=${ns_r#0b}; case $ns_r in '' | *[!01_]*) return 1 ;; *[01]*) return 0 ;; esac; return 1 ;;
  esac
  ns_sexagesimal=0
  case $ns_r in
    .*) ns_r=${ns_r#.}; ns_eat_num || return 1 ;;
    *)
      ns_eat_num || return 1
      while ns_eat_char :; do ns_sexagesimal=1; ns_eat_num || return 1; done
      if ns_eat_char .; then ns_eat_num || true; fi
      ;;
  esac
  if [ "$ns_sexagesimal" -eq 0 ] && ns_eat_char e; then
    ns_eat_char '[-+]' || true
    ns_eat_num || return 1
  fi
  [ -z "$ns_r" ]
}

# Takes a value in its original case. Succeeds when the whole value is a YAML 1.1 date or timestamp.
is_timestamp() {
  case $1 in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) return 0 ;; esac
  ns_r=$1
  ns_eat_count 4 4 && ns_eat_char - && ns_eat_count 1 2 && ns_eat_char - && ns_eat_count 1 2 || return 1
  if ns_eat_char '[Tt]'; then :; else
    ns_eat_char ' ' || return 1
    while ns_eat_char ' '; do :; done
  fi
  ns_eat_count 1 2 && ns_eat_char : && ns_eat_count 2 2 && ns_eat_char : && ns_eat_count 2 2 || return 1
  if ns_eat_char .; then ns_eat_count 0 99 || return 1; fi
  while ns_eat_char ' '; do :; done
  if ns_eat_char Z; then :; elif ns_eat_char '[-+]'; then
    ns_eat_count 1 2 || return 1
    if ns_eat_char :; then ns_eat_count 2 2 || return 1; fi
  fi
  [ -z "$ns_r" ]
}

# Takes a key name and its raw value, and reads $file and $lineno. Sets $value (unquoted, no edge spaces) or fails and returns 1.
# Line-based, so it accepts one shape: a single-line scalar that is plain or wrapped in one pair of matching quotes.
# Every shape it cannot judge fails as "unsupported", so a file that a YAML parser rejects or reads differently never passes.
skill_scalar() {
  value=$2
  while :; do case $value in ' '*) value=${value# } ;; *) break ;; esac; done
  while :; do case $value in *' ') value=${value% } ;; *) break ;; esac; done
  case $value in
    '') fail "$file:$lineno: $1 is empty"; return 1 ;;
    '|'* | '>'*) fail "$file:$lineno: unsupported: $1 is a block scalar (| or >), write it on one line"; return 1 ;;
    '"'* | "'"*)
      q=${value%"${value#?}"}
      inner=${value#?}
      case $inner in
        *"$q") inner=${inner%?} ;;
        *) fail "$file:$lineno: unsupported: $1 starts with a quote that does not close at the end of the line"; return 1 ;;
      esac
      case $inner in
        *"$q"*) fail "$file:$lineno: unsupported: $1 holds its own quote character ($q) inside the quotes"; return 1 ;;
      esac
      # A double-quoted value reads escapes, and an invalid one is a parse error.
      if [ "$q" = '"' ]; then
        case $inner in *'\'*) fail "$file:$lineno: unsupported: $1 has a backslash inside double quotes"; return 1 ;; esac
      fi
      [ -n "${inner// /}" ] || { fail "$file:$lineno: $1 is empty"; return 1; }
      value=$inner
      ;;
    *)
      case $value in
        '['* | ']'* | '{'* | '}'* | ','* | '&'* | '*'* | '!'* | '%'* | '@'* | '`'* | '#'* | '-' | '?' | ':' | '- '* | '? '* | ': '*)
          fail "$file:$lineno: unsupported: $1 starts with a YAML indicator, wrap it in quotes"; return 1 ;;
        *' #'*) fail "$file:$lineno: unsupported: $1 has ' #', YAML reads it as a comment, wrap it in quotes"; return 1 ;;
        *': '*) fail "$file:$lineno: $1 contains ': ' and is not wrapped in quotes"; return 1 ;;
        *:) fail "$file:$lineno: unsupported: $1 ends with a colon, wrap it in quotes"; return 1 ;;
      esac
      # YAML reads these plain values as null, a boolean, a number or a date, not as a string.
      # Every arm matches the whole value: "No rules apply." and "0x prefixed hex rules." are strings.
      lower=$(printf '%s' "$value" | tr 'A-Z' 'a-z')
      nonstring=0
      case $lower in
        null | '~' | yes | no | true | false | on | off | .inf | +.inf | -.inf | .nan) nonstring=1 ;;
        *) if is_number "$lower" || is_timestamp "$value"; then nonstring=1; fi ;;
      esac
      if [ "$nonstring" -eq 1 ]; then
        fail "$file:$lineno: $1 is not a string (YAML reads $value as null, a boolean, a number or a date), wrap it in quotes"
        return 1
      fi
      ;;
  esac
  return 0
}

# Takes a SKILL.md path and its folder name. The frontmatter is line 2 up to the first line that is exactly ---.
# Reads with IFS= and -r so that leading spaces and backslashes reach the checks, and tests with case globs, not =~.
check_skill() {
  file=$1
  folder=$2
  lineno=0
  closed=0
  names=0
  descs=0
  name_ok=0
  desc_ok=0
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
      *$'\r'* | *$'\t'*) fail "$file:$lineno: unsupported: a carriage return or tab in the frontmatter"; continue ;;
    esac
    case $line in '' | '#'*) continue ;; esac
    key=${line%%:*}
    rest=${line#*:}
    case $line in *:*) ;; *) fail "$file:$lineno: unsupported: line is not key: value"; continue ;; esac
    case $key in '' | *[!A-Za-z0-9_-]*) fail "$file:$lineno: unsupported: line is not key: value"; continue ;; esac
    case $rest in '' | ' '*) ;; *) fail "$file:$lineno: unsupported: line is not key: value"; continue ;; esac
    case $key in
      name)
        names=$((names + 1))
        if skill_scalar name "$rest"; then name=$value; name_ok=1; fi
        ;;
      description)
        descs=$((descs + 1))
        if skill_scalar description "$rest"; then desc=$value; desc_ok=1; fi
        ;;
      *)
        skill_scalar "$key" "$rest" || true
        ;;
    esac
  done <"$file"
  [ "$closed" -eq 1 ] || fail "$file: the frontmatter has no closing --- line"
  [ "$names" -eq 1 ] || fail "$file: expected one name: line, found $names"
  [ "$descs" -eq 1 ] || fail "$file: expected one description: line, found $descs"
  if [ "$name_ok" -eq 1 ] && [ "$name" != "$folder" ]; then
    fail "$file: name: $name is not the folder name $folder"
  fi
  if [ "$desc_ok" -eq 1 ]; then
    # Characters, not bytes: dropping the UTF-8 continuation bytes leaves one byte per character.
    chars=$(printf '%s' "$desc" | LC_ALL=C tr -d '\200-\277' | wc -c)
    [ "$((chars))" -le 1024 ] || fail "$file: description has $((chars)) characters, the limit is 1024"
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
selftest_skill() {
  selftest_n=$((selftest_n + 1))
  label=$1
  part=$2
  shift 2
  mkdir -p "$selftest_root/$selftest_n/demo"
  {
    for line in "$@"; do printf '%s\n' "$line"; done
    case $label in unclosed*) ;; *) printf '%s\n' '---' 'body' ;; esac
  } >"$selftest_root/$selftest_n/demo/SKILL.md"
  selftest_check "$label" "$part" "$selftest_root/$selftest_n/demo"
}

# Takes a label and the file name to put in an otherwise empty folder, or '' for none. The check must report a missing SKILL.md.
selftest_folder() {
  selftest_n=$((selftest_n + 1))
  mkdir -p "$selftest_root/$selftest_n/demo"
  [ -z "$2" ] || printf '%s\n' '---' 'name: demo' 'description: Rules for a demo.' '---' >"$selftest_root/$selftest_n/demo/$2"
  selftest_check "$1" 'no SKILL.md' "$selftest_root/$selftest_n/demo"
}

ascii1024=$(head -c 1024 /dev/zero | tr '\0' 'a')
korean1024=
i=0
while [ "$i" -lt 1024 ]; do korean1024="${korean1024}가"; i=$((i + 1)); done

selftest_skill 'valid, plain' '' --- 'name: demo' 'description: Rules for a demo.'
selftest_skill 'valid, quoted with a colon and a space' '' --- 'name: demo' 'description: "Rules: for a demo."' "license: 'MIT'"
selftest_skill 'valid, 1024 characters' '' --- 'name: demo' "description: $ascii1024"
selftest_skill 'valid, 1024 multibyte characters' '' --- 'name: demo' "description: $korean1024"
selftest_skill 'line 1 is not ---' 'line 1 is not exactly ---' 'name: demo' 'description: Rules for a demo.' ---
selftest_skill 'unclosed frontmatter' 'no closing ---' --- 'name: demo' 'description: Rules for a demo.'
selftest_skill 'no name' 'expected one name: line, found 0' --- 'description: Rules for a demo.'
selftest_skill 'two descriptions' 'expected one description: line, found 2' --- 'name: demo' 'description: One.' 'description: Two.'
selftest_skill 'name is not the folder name' 'is not the folder name' --- 'name: other' 'description: Rules for a demo.'
selftest_skill 'empty description' 'description is empty' --- 'name: demo' 'description:'
selftest_skill 'empty quoted description' 'description is empty' --- 'name: demo' 'description: ""'
selftest_skill 'description over 1024 characters' 'description has 1025 characters' --- 'name: demo' "description: ${ascii1024}a"
selftest_skill 'block scalar' 'block scalar' --- 'name: demo' 'description: >' '  Rules for a demo.'
selftest_skill 'continuation line' 'line is not key: value' --- 'name: demo' 'description: Rules for' '  a demo.'
selftest_skill 'key without a space after the colon' 'line is not key: value' --- 'name:demo' 'description: Rules for a demo.'
selftest_skill 'unclosed quote' 'does not close' --- 'name: demo' 'description: "Rules for a demo.'
selftest_skill 'quote inside the quotes' 'holds its own quote' --- 'name: demo' 'description: "Rules "for" a demo."'
selftest_skill 'backslash in double quotes' 'backslash inside double quotes' --- 'name: demo' 'description: "Rules \d for a demo."'
selftest_skill 'colon and space in a plain value' "contains ': '" --- 'name: demo' 'description: Rules: for a demo.'
selftest_skill 'trailing colon' 'ends with a colon' --- 'name: demo' 'description: Rules for a demo:'
selftest_skill 'space and hash' "has ' #'" --- 'name: demo' 'description: Rules for a demo # note'
selftest_skill 'leading indicator' 'YAML indicator' --- 'name: demo' 'description: [Rules] for a demo.'
selftest_skill 'carriage return' 'carriage return or tab' --- 'name: demo' "description: Rules for a demo.$(printf '\r')"
selftest_skill 'tab' 'carriage return or tab' --- 'name: demo' "description: Rules for$(printf '\t')a demo."
selftest_skill 'null' 'is not a string' --- 'name: demo' 'description: null'
selftest_skill 'tilde' 'is not a string' --- 'name: demo' 'description: ~'
selftest_skill 'number' 'is not a string' --- 'name: demo' 'description: 123'
selftest_skill 'exponent' 'is not a string' --- 'name: demo' 'description: 1e3'
selftest_skill 'date' 'is not a string' --- 'name: demo' 'description: 2020-01-01'
selftest_skill 'boolean yes' 'is not a string' --- 'name: demo' 'description: Yes'
selftest_skill 'boolean off' 'is not a string' --- 'name: demo' 'description: OFF'
selftest_skill 'float with a sign and an exponent' 'is not a string' --- 'name: demo' 'description: -1.5e+3'
selftest_skill 'sexagesimal number' 'is not a string' --- 'name: demo' 'description: 1:30:15'
selftest_skill 'hex number' 'is not a string' --- 'name: demo' 'description: 0x1F'
selftest_skill 'octal number' 'is not a string' --- 'name: demo' 'description: 0o17'
selftest_skill 'binary number' 'is not a string' --- 'name: demo' 'description: -0b1010'
selftest_skill 'timestamp' 'is not a string' --- 'name: demo' 'description: 2020-01-01 12:00:00'
selftest_skill 'timestamp with a fraction and a zone' 'is not a string' --- 'name: demo' 'description: 2001-12-14 21:59:43.10 -5'
selftest_skill 'valid, starts with a boolean word' '' --- 'name: demo' 'description: No rules apply.'
selftest_skill 'valid, starts with yes' '' --- 'name: demo' 'description: Yes, this skill helps.'
selftest_skill 'valid, starts with null' '' --- 'name: demo' 'description: Null handling rules.'
selftest_skill 'valid, starts with a date' '' --- 'name: demo' 'description: 2020-01-01 release notes.'
selftest_skill 'valid, starts with 0b' '' --- 'name: demo' 'description: 0bject rules.'
selftest_skill 'valid, starts with 0x' '' --- 'name: demo' 'description: 0x prefixed hex rules.'
selftest_skill 'valid, starts with 0b digits' '' --- 'name: demo' 'description: 0b1010 and friends.'
selftest_skill 'valid, starts with 0o digits' '' --- 'name: demo' 'description: 0o17 octal rules.'
selftest_skill 'valid, 0x alone' '' --- 'name: demo' 'description: 0x'
selftest_skill 'valid, starts with a number' '' --- 'name: demo' 'description: 123 rules.'
selftest_skill 'valid, digits and hyphens' '' --- 'name: demo' 'description: 1-2-3'
selftest_skill 'non-string name' 'is not a string' --- 'name: true' 'description: Rules for a demo.'
selftest_skill 'another key holds a nested mapping on one line' "contains ': '" --- 'name: demo' 'description: Rules for a demo.' 'metadata: foo: bar'
selftest_skill 'another key holds a non-string' 'is not a string' --- 'name: demo' 'description: Rules for a demo.' 'version: 1.0'
selftest_skill 'another key is empty' 'metadata is empty' --- 'name: demo' 'description: Rules for a demo.' 'metadata:'
selftest_folder 'a folder without SKILL.md' ''
selftest_folder 'a folder with skill.md in lower case' skill.md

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
