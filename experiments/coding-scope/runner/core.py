"""Pure rules of the runner: the command, the environment, the job, the cost and the order."""

import collections
import json
import os
import random

TASKS = tuple("A%d" % number for number in range(1, 9))
CONDITIONS = ("none", "r5-9", "full", "skill-only")
BUDGET_USD = "1.00"
TIMEOUT_SECONDS = 1800
AGENT_ENV_NAMES = ("HOME", "PATH", "USER", "LOGNAME", "SHELL", "TMPDIR", "LANG", "TERM")
GIT_ENV = {"GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}


class Job(collections.namedtuple("Job", "task cond n conditions runs")):
    __slots__ = ()

    @property
    def name(self):
        return "%s-%s-%d" % (self.task, self.cond, self.n)


def agent_env(environ):
    env = {name: environ[name] for name in AGENT_ENV_NAMES if name in environ}
    env.update(GIT_ENV)
    return env


def claude_argv(cond, plugin_dir):
    argv = ["claude", "-p", "--verbose", "--model", "sonnet", "--output-format", "stream-json",
            "--setting-sources", "project"]
    if cond != "none":
        argv += ["--plugin-dir", plugin_dir]
    argv += ["--permission-mode", "dontAsk",
             "--allowedTools", "Edit(./**)", "Write(./**)", "Bash(python3 -m unittest)",
             "Bash(python3 -m unittest *)", "Bash(git add *)", "Bash(git commit *)",
             "--disallowedTools", "AskUserQuestion", "Edit(./.git/**)", "Write(./.git/**)",
             "--max-budget-usd", BUDGET_USD]
    return argv


def parse_job(line):
    data = json.loads(line)  # json.JSONDecodeError is a ValueError
    if not isinstance(data, dict) or sorted(data) != sorted(Job._fields):
        raise ValueError("a job is one JSON object with the keys %s" % ", ".join(Job._fields))
    if data["task"] not in TASKS or data["cond"] not in CONDITIONS:
        raise ValueError("unknown task or condition: %r %r" % (data["task"], data["cond"]))
    if type(data["n"]) is not int or data["n"] < 1:
        raise ValueError("n is a positive whole number: %r" % (data["n"],))
    for key in ("conditions", "runs"):
        if not isinstance(data[key], str) or not os.path.isabs(data[key]):
            raise ValueError("%s is an absolute path: %r" % (key, data[key]))
    return Job(**data)


def parse_cost(lines):
    """The total_cost_usd of the last result event, or "" when there is none."""
    cost = ""
    for line in lines:
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if isinstance(event, dict) and event.get("type") == "result":
            cost = event.get("total_cost_usd", "")
            cost = "" if cost is None else cost  # a null cost is no cost
    return cost


def schedule(seed):
    """The order of the paid runs: 2 blocks, each holds every task and condition once."""
    cells = [(task, cond) for task in TASKS for cond in CONDITIONS]
    order = random.Random(seed)
    return [(task, cond, block) for block in (1, 2) for task, cond in order.sample(cells, len(cells))]


def check_outside(path, folder):
    """Refuse path when it is folder or lies in it, by any name."""
    current = os.path.realpath(path)
    while True:
        # samefile also catches another spelling on a file system that ignores case.
        if os.path.exists(current) and os.path.samefile(current, folder):
            raise ValueError("%s is inside %s" % (path, folder))
        parent = os.path.dirname(current)
        if parent == current:
            return
        current = parent
