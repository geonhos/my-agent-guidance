"""The mutation gate: python3 -I check_gate.py

Fails when a row of BEHAVIOURS.md lacks a test or a mutant, when a mutant of
mutants.json does not make its test fail, or when the unchanged tests fail.
Each mutant runs in a copy of this folder. No test calls a model.
"""

import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
UNITTEST = [sys.executable, "-I", "-B", "-m", "unittest"]
# A test that fails with one of these did not fail for the behaviour: the mutant is broken.
BROKEN = ("NameError", "SyntaxError", "IndentationError", "ImportError", "ModuleNotFoundError",
          "UnboundLocalError", "AttributeError", "_FailedTest")
# The tests find a fake claude only. With this PATH a mistake cannot reach the real one.
ENV = {"HOME": os.path.expanduser("~"), "PATH": "/usr/bin:/bin", "TMPDIR": tempfile.gettempdir(), "LANG": "C"}


# Words that claim more than the one path of a row.
BANNED = re.compile(r"\b(any|every|ever|never|always|however|all|whatever)\b", re.IGNORECASE)


def table(text):
    """The rows of BEHAVIOURS.md: id -> (tests, mutant ids). A row of a wrong shape raises."""
    rows = {}
    for line in text.splitlines():
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if "|" not in line or not cells[0].startswith("B"):
            continue
        if not re.match(r"B\d+[a-z]?$", cells[0]):
            raise ValueError("mistyped row id: %s" % cells[0])
        if len(cells) != 7 or cells[0] in rows:
            raise ValueError("bad or repeated row: %s" % cells[0])
        row, when, result, uncovered = cells[:4]
        if not uncovered:
            raise ValueError("%s: the not covered cell is empty" % row)
        if BANNED.search(when) or BANNED.search(result):
            raise ValueError("%s: a banned word in when or result" % row)
        if ";" in when:
            raise ValueError("%s: when names more than one path" % row)
        if any(len(cell.split()) > 25 for cell in cells):
            raise ValueError("%s: a cell has more than 25 words" % row)
        rows[row] = tuple(re.findall(r"`([^`]+)`", cell) for cell in cells[5:])
    return rows


def check_table(rows, mutants):
    """Each row has tests and mutants, each mutant has a row, and each listed test has a mutant."""
    errors = []
    ids = [mutant["id"] for mutant in mutants]
    errors += ["mutant %s appears twice" % name for name in sorted(set(ids)) if ids.count(name) > 1]
    for row, (tests, names) in rows.items():
        if not tests or not names:
            errors.append("%s lacks a test or a mutant" % row)
        own = [mutant for mutant in mutants if mutant["behaviour"] == row]
        if sorted(names) != sorted(mutant["id"] for mutant in own):
            errors.append("%s: the table and mutants.json name different mutants" % row)
        used = [mutant["test"] for mutant in own]
        errors += ["%s: %s is not a listed test" % (row, test) for test in used if test not in tests]
        errors += ["%s: no mutant fails %s" % (row, test) for test in tests if test not in used]
    errors += ["mutant %s has no row" % mutant["id"] for mutant in mutants if mutant["behaviour"] not in rows]
    return errors


def run_tests(folder, names, timeout):
    command = UNITTEST + (names or ["discover", "-s", os.path.join(folder, "tests"), "-t", folder])
    return subprocess.run(command, cwd=folder, env=ENV, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          universal_newlines=True, timeout=timeout)


def copy_tree(target):
    """A copy of this folder at the same depth, because the runner finds the repository above it."""
    folder = os.path.join(target, "repo", "experiments", "coding-scope")
    shutil.copytree(HERE, folder, ignore=shutil.ignore_patterns("__pycache__"))
    return folder


def check_mutant(mutant, timeout=120):
    """Return why this mutant does not show that its test guards the behaviour, or None."""
    with tempfile.TemporaryDirectory() as target:
        folder = copy_tree(os.path.realpath(target))
        path = os.path.join(folder, mutant["file"])
        with open(path) as handle:
            source = handle.read()
        if source.count(mutant["find"]) != 1:
            return "find occurs %d times in %s" % (source.count(mutant["find"]), mutant["file"])
        changed = source.replace(mutant["find"], mutant["replace"])
        try:
            compile(changed, path, "exec")
        except SyntaxError as error:
            return "the mutant does not compile: %s" % error
        with open(path, "w") as handle:
            handle.write(changed)
        select = ["discover", "-s", os.path.join(folder, "tests"), "-t", folder, "-k", "*." + mutant["test"]]
        try:
            done = run_tests(folder, select, timeout)
        except subprocess.TimeoutExpired:
            return "the test did not finish in %d s" % timeout
    if "Ran 1 test" not in done.stdout:
        return "%s names no single test" % mutant["test"]
    if done.returncode == 0:
        return "survived: %s passes" % mutant["test"]
    broken = [name for name in BROKEN if name in done.stdout]
    if broken:
        return "the test failed with %s, not for the behaviour:\n%s" % (", ".join(broken), done.stdout)
    return None


def main():
    started = time.monotonic()
    with open(os.path.join(HERE, "BEHAVIOURS.md")) as handle:
        rows = table(handle.read())
    with open(os.path.join(HERE, "mutants.json")) as handle:
        mutants = json.load(handle)
    errors = check_table(rows, mutants) if rows else ["BEHAVIOURS.md has no row"]
    with tempfile.TemporaryDirectory() as target:
        clean = run_tests(copy_tree(os.path.realpath(target)), None, 600)
    if clean.returncode:
        errors.append("the unchanged tests fail:\n%s" % clean.stdout)
    else:
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            for mutant, error in zip(mutants, pool.map(check_mutant, mutants)):
                print("%s %s: %s" % ("FAIL" if error else "ok  ", mutant["id"], error or mutant["test"]))
                if error:
                    errors.append("mutant %s: %s" % (mutant["id"], error))
    for error in errors:
        print("error: %s" % error)
    print("%d behaviours, %d mutants, %d errors, %.0f s"
          % (len(rows), len(mutants), len(errors), time.monotonic() - started))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
