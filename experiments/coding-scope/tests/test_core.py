import json
import os
import shutil
import tempfile
import unittest

from runner import core

PLUGIN = "/scratch/plugin"
PERMISSION_FLAGS = ("--permission-mode", "--allowedTools", "--disallowedTools")


def flags(argv):
    return sorted(item for item in argv if item.startswith("-"))


def values(argv, flag):
    """The arguments that follow flag, up to the next flag."""
    found = []
    for item in argv[argv.index(flag) + 1:]:
        if item.startswith("-"):
            break
        found.append(item)
    return found


def job_line(**changes):
    job = {"task": "A1", "cond": "full", "n": 1, "conditions": "/c", "runs": "/r"}
    job.update(changes)
    return json.dumps(job)


class CommandTest(unittest.TestCase):
    def test_argv_per_condition(self):
        none = core.claude_argv("none", PLUGIN)
        self.assertEqual("claude", none[0])
        # Each flag once: a second --max-budget-usd would override the first.
        self.assertEqual(
            ["--allowedTools", "--disallowedTools", "--max-budget-usd", "--model", "--output-format",
             "--permission-mode", "--setting-sources", "--verbose", "-p"], flags(none))
        self.assertEqual(["sonnet"], values(none, "--model"))
        self.assertEqual(["stream-json"], values(none, "--output-format"))
        self.assertEqual(["project"], values(none, "--setting-sources"))
        for cond in ("r5-9", "full", "skill-only"):
            argv = core.claude_argv(cond, PLUGIN)
            self.assertEqual([PLUGIN], values(argv, "--plugin-dir"))
            at = argv.index("--plugin-dir")
            self.assertEqual(none, argv[:at] + argv[at + 2:], cond)

    def test_permissions(self):
        argv = core.claude_argv("full", PLUGIN)
        self.assertEqual(
            {"--permission-mode": ["dontAsk"],
             "--allowedTools": ["Bash(git add *)", "Bash(git commit *)", "Bash(python3 -m unittest *)",
                                "Bash(python3 -m unittest)", "Edit(./**)", "Write(./**)"],
             "--disallowedTools": ["AskUserQuestion", "Edit(./.git/**)", "Write(./.git/**)"]},
            {flag: sorted(values(argv, flag)) for flag in PERMISSION_FLAGS})

    def test_agent_env(self):
        caller = {"HOME": "/h", "PATH": "/p", "USER": "u", "LOGNAME": "u", "SHELL": "/bin/sh", "TMPDIR": "/t",
                  "LANG": "C", "TERM": "dumb", "OLDPWD": "/o", "CLAUDE_X": "1", "HARNESS_ROLE": "worker",
                  "ANTHROPIC_API_KEY": "k", "GIT_DIR": "/g"}
        self.assertEqual(
            {"HOME": "/h", "PATH": "/p", "USER": "u", "LOGNAME": "u", "SHELL": "/bin/sh", "TMPDIR": "/t",
             "LANG": "C", "TERM": "dumb", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"},
            core.agent_env(caller))
        self.assertEqual({"GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}, core.agent_env({}))

    def test_budget_fixed(self):
        for cond in ("none", "r5-9", "full", "skill-only"):
            self.assertEqual(["1.00"], values(core.claude_argv(cond, PLUGIN), "--max-budget-usd"), cond)
        for key in ("budget", "max_budget_usd", "--max-budget-usd"):
            with self.assertRaises(ValueError, msg=key):
                core.parse_job(job_line(**{key: "5.00"}))


class JobTest(unittest.TestCase):
    def test_parse_job(self):
        job = core.parse_job(job_line(task="A8", cond="r5-9", n=2))
        self.assertEqual(("A8", "r5-9", 2, "/c", "/r", "A8-r5-9-2"), tuple(job) + (job.name,))

    def test_parse_job_refuses_a_bad_job(self):
        bad = ["", "A1 full 1", "[]", job_line(task="A9"), job_line(task="../A1"), job_line(cond="other"),
               job_line(n=0), job_line(n="1"), job_line(n=True), job_line(runs="relative"),
               job_line(conditions=""), job_line(runs=None), json.dumps({"task": "A1"})]
        for line in bad:
            with self.assertRaises(ValueError, msg=line):
                core.parse_job(line)


class CostTest(unittest.TestCase):
    def test_cost_parse(self):
        result = '{"type": "result", "total_cost_usd": %s}'
        cases = [
            ("the last result event wins", [result % "0.1", '{"type": "assistant"}', result % "0.5"], 0.5),
            ("a null cost is no value", [result % "0.1", result % "null"], ""),
            ("no result event", ['{"type": "assistant", "total_cost_usd": 9}'], ""),
            ("lines that are no JSON object", ["not json", "[1]", "", result % "0.25", "{cut"], 0.25),
        ]
        for name, lines, expected in cases:
            self.assertEqual(expected, core.parse_cost(lines), name)


class ScheduleTest(unittest.TestCase):
    CELLS = sorted((task, cond) for task in ("A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8")
                   for cond in ("none", "r5-9", "full", "skill-only"))

    def test_schedule(self):
        order = core.schedule(1)
        self.assertEqual(64, len(order))
        self.assertEqual([1] * 32 + [2] * 32, [block for _, _, block in order])
        first = [(task, cond) for task, cond, _ in order[:32]]
        second = [(task, cond) for task, cond, _ in order[32:]]
        self.assertEqual(self.CELLS, sorted(first))
        self.assertEqual(self.CELLS, sorted(second))
        # The same order in both blocks would line an order effect up with the condition.
        self.assertNotEqual(first, second)
        self.assertEqual(order, core.schedule(1))
        self.assertNotEqual(order, core.schedule(2))


class PathTest(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.repo = os.path.join(self.tmp, "repo")
        os.makedirs(os.path.join(self.repo, "sub"))
        os.symlink(os.path.join(self.repo, "sub"), os.path.join(self.tmp, "link"))

    def test_paths_outside_repo(self):
        for path in ("repo", "repo/sub", "repo/not/yet/made", "link", "link/new", "repo/../repo/sub"):
            with self.assertRaises(ValueError, msg=path):
                core.check_outside(os.path.join(self.tmp, path), self.repo)
        for path in ("runs", "repo-sibling", "new/folder"):
            core.check_outside(os.path.join(self.tmp, path), self.repo)


if __name__ == "__main__":
    unittest.main()
