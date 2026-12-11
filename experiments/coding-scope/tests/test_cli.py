import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

import run
from runner import core, proc

HERE = os.path.dirname(os.path.abspath(__file__))
EXPERIMENT = os.path.dirname(HERE)
RUN = os.path.join(EXPERIMENT, "run.py")
RESULTS = ["diff.patch", "exit_code", "leftover_pids", "plugin_commit", "stderr.log", "stream.jsonl",
           "timed_out", "total_cost_usd"]
COND = "skill-only"  # mkdtemp never puts this into a name, so a hit is a real leak


def read(*parts):
    with open(os.path.join(*parts)) as handle:
        return handle.read()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)


class RunnerTest(unittest.TestCase):
    """Run run.py as the user does, with a fake claude first on PATH."""

    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        for name in ("bin", "home", "tmp"):
            os.mkdir(self.path(name))
        self.runs, self.conditions = self.path("results"), self.path("conds")
        write(self.path("conds", "commit"), "abc123\n")
        write(self.path("conds", COND, "plugins", "coding", "plugin.json"), "{}")
        write(self.path("bin", "claude"), "#!%s -I\n%s" % (sys.executable, read(HERE, "fake_claude.py")))
        os.chmod(self.path("bin", "claude"), 0o755)
        self.env = {"HOME": self.path("home"), "PATH": self.path("bin") + ":/usr/bin:/bin",
                    "TMPDIR": self.path("tmp"), "LANG": "C"}
        # The real claude must be out of reach: a call to it costs money.
        self.assertEqual(self.path("bin", "claude"), shutil.which("claude", path=self.env["PATH"]))
        self.plan()
        self.addCleanup(self.stop_fakes)

    def path(self, *parts):
        return os.path.join(self.tmp, *parts)

    def plan(self, **plan):
        plan.setdefault("runs", self.runs)
        write(self.path("bin", "plan.json"), json.dumps(plan))

    def job(self, **changes):
        job = {"task": "A1", "cond": COND, "n": 1, "conditions": self.conditions, "runs": self.runs}
        job.update(changes)
        return json.dumps(job) + "\n"

    def start(self, command, text, **env):
        write(self.path("order.jsonl"), text)
        full = dict(self.env, **env)
        with open(self.path("order.jsonl")) as order:
            return subprocess.Popen([sys.executable, "-I", RUN, command], stdin=order, env=full,
                                    cwd=self.tmp if command == "order" else self.cwd(),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)

    def cwd(self):
        os.makedirs(self.runs, exist_ok=True)
        return self.runs

    def run_runner(self, command="run", text=None, **env):
        process = self.start(command, self.job() if text is None else text, **env)
        out, err = process.communicate(timeout=60)
        return process.returncode, out, err

    def records(self):
        names = sorted(name for name in os.listdir(self.path("bin")) if name.startswith("record-"))
        return [json.loads(read(self.path("bin", name))) for name in names]

    def stop_fakes(self):
        for record in self.records():
            for pid in (record["pid"], record.get("child")):
                try:
                    if pid:
                        os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass

    def scratch(self):
        return [name for name in os.listdir(self.path("tmp")) if name.startswith("run-")]

    def signal_runner_at(self, command):
        """Put a git on PATH that sends SIGTERM to the runner when it runs this git command."""
        write(self.path("bin", "git"), '#!/bin/sh\ncase "$*" in *" %s "*) kill -TERM $PPID ;; esac\n'
                                       'exec /usr/bin/git "$@"\n' % command)
        os.chmod(self.path("bin", "git"), 0o755)

    def results(self, name="A1-%s-1" % COND):
        return sorted(os.listdir(os.path.join(self.runs, name)))


class RunTest(RunnerTest):
    def test_run_saves_results(self):
        self.plan(status=3)
        status, _, err = self.run_runner()
        self.assertEqual(3, status, err)
        self.assertEqual(RESULTS, self.results())
        job = os.path.join(self.runs, "A1-%s-1" % COND)
        self.assertEqual(("3\n", "no\n", "0.25\n", "abc123\n", "\n"),
                         tuple(read(job, name) for name in
                               ("exit_code", "timed_out", "total_cost_usd", "plugin_commit", "leftover_pids")))
        self.assertIn("+++ b/agent.txt\n", read(job, "diff.patch"))
        self.assertEqual(read(EXPERIMENT, "fixtures", "A1", "prompt.txt"), self.records()[0]["prompt"])
        self.assertEqual([], self.scratch())

    def test_nothing_names_the_job(self):
        leaks = {"OLDPWD": self.runs, "CAMPAIGN": COND}
        status, _, err = self.run_runner(**leaks)
        self.assertEqual(0, status, err)
        record = self.records()[0]
        self.assertIn("run.py", record["kernel"])
        self.assertIn("n/", record["parent_files"])
        for secret in (COND, self.runs, self.conditions, self.path("order.jsonl"), "fixtures"):
            self.assertNotIn(secret, record["kernel"])
            self.assertNotIn(secret, record["parent_files"])

    def test_claude_env(self):
        status, _, err = self.run_runner(OLDPWD="/o", CLAUDE_X="1", HARNESS_ROLE="worker",
                                         ANTHROPIC_API_KEY="not-a-key")
        self.assertEqual(0, status, err)
        # The Python of macOS adds the last three names to the fake itself.
        added = {"LC_CTYPE", "__CF_USER_TEXT_ENCODING", "__PYVENV_LAUNCHER__"}
        self.assertEqual(["GIT_CONFIG_GLOBAL", "GIT_CONFIG_NOSYSTEM", "HOME", "LANG", "PATH", "TMPDIR"],
                         sorted(set(self.records()[0]["env"]) - added))

    def test_work_copy_holds_the_fixture_repo_only(self):
        self.assertEqual(0, self.run_runner()[0])
        fixture = os.listdir(os.path.join(EXPERIMENT, "fixtures", "A1", "repo"))
        self.assertEqual(sorted(set(fixture) - {"__pycache__"} | {".git"}), self.records()[0]["files"])

    def test_timeout_is_recorded(self):
        # In this process, so that the test can shorten the 30 minutes. env holds the fake claude only.
        self.plan(action="wait")
        with mock.patch.object(core, "TIMEOUT_SECONDS", 1):
            status = run.run_job(core.parse_job(self.job()), core.agent_env(self.env), lambda: False)
        self.assertEqual(142, status)
        job = os.path.join(self.runs, "A1-%s-1" % COND)
        self.assertEqual(("142\n", "yes\n"), (read(job, "exit_code"), read(job, "timed_out")))

    def test_no_call_without_lsof(self):
        # Without lsof a child that left the group is not found, and that shows only after the paid call.
        with mock.patch.object(proc, "LSOF", "/nonexistent"), self.assertRaises(FileNotFoundError):
            run.run_job(core.parse_job(self.job()), core.agent_env(self.env), lambda: False)
        # The count only: a record made in this process holds the environment of the developer.
        self.assertEqual(0, len(self.records()))
        self.assertFalse(os.path.exists(self.runs) and os.listdir(self.runs))

    def test_claim_before_call(self):
        self.assertEqual(0, self.run_runner()[0])
        self.assertEqual(["A1-%s-1" % COND], self.records()[0]["claimed"])

    def test_preflight_before_model(self):
        plugin = self.path("conds", COND, "plugins", "coding")
        cases = [
            ("no job", "", None),
            ("two jobs for run", self.job() + self.job(n=2), None),
            ("runs inside the repository", self.job(runs=os.path.join(EXPERIMENT, "runs")), None),
            ("plugin missing", self.job(cond="full"), None),
            ("plugin file unreadable", self.job(), lambda: os.chmod(os.path.join(plugin, "plugin.json"), 0)),
            # Each case breaks one thing, so the chmod of the case above is undone here.
            ("no claude", self.job(), lambda: (os.chmod(os.path.join(plugin, "plugin.json"), 0o644),
                                           os.rename(self.path("bin", "claude"), self.path("bin", "x")))),
        ]
        for name, text, break_it in cases:
            if break_it:
                break_it()
            status, _, err = self.run_runner(text=text)
            self.assertEqual(1, status, (name, err))
            self.assertEqual([], self.records(), name)
            self.assertEqual([], os.listdir(self.runs), name)
            self.assertEqual([], self.scratch(), name)

    def test_finished_job_is_not_paid_again(self):
        self.assertEqual(0, self.run_runner()[0])
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        self.assertEqual(1, len(self.records()))

    def test_failure_after_call_keeps_output(self):
        self.plan(action="break")
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        failed = os.path.join(self.runs, "A1-%s-1.failed-1" % COND)
        self.assertIn('"total_cost_usd": 0.25', read(failed, "stream.jsonl"))
        self.assertEqual("0\n", read(failed, "exit_code"))
        self.assertEqual([], self.results())
        self.assertEqual(1, self.run_runner()[0])
        self.assertEqual(1, len(self.records()))

    def test_leftover_child_is_killed_and_recorded(self):
        self.plan(action="setsid")
        status, _, err = self.run_runner()
        self.assertEqual(0, status, err)
        child = self.records()[0]["child"]
        self.assertEqual("%d\n" % child, read(self.runs, "A1-%s-1" % COND, "leftover_pids"))

    def test_signal_during_call(self):
        for number, stop in enumerate((signal.SIGINT, signal.SIGTERM, signal.SIGHUP), 1):
            self.plan(action="wait")
            process = self.start("run", self.job(n=number))
            self.addCleanup(process.kill)
            end = time.monotonic() + 60
            while len(self.records()) < number:
                self.assertIsNone(process.poll(), process.returncode)
                self.assertLess(time.monotonic(), end)
                time.sleep(0.01)
            process.send_signal(stop)
            _, err = process.communicate(timeout=30)
            self.assertEqual(130, process.returncode, (stop, err))
            with self.assertRaises(ProcessLookupError, msg=stop):
                os.kill(self.records()[number - 1]["pid"], 0)
            name = "A1-%s-%d" % (COND, number)
            self.assertIn("total_cost_usd", read(self.runs, name + ".failed-1", "stream.jsonl"))
            self.assertEqual("130\n", read(self.runs, name + ".failed-1", "exit_code"))
            self.assertEqual([], self.results(name))


    def test_signal_before_call_starts_none(self):
        self.signal_runner_at("rev-parse")  # the last git command of the set-up
        status, _, err = self.run_runner()
        self.assertEqual(130, status, err)
        self.assertEqual([], self.records())
        self.assertEqual([], os.listdir(self.runs))
        self.assertEqual([], self.scratch())

    def test_signal_after_call_finishes_the_save(self):
        self.signal_runner_at("diff")
        status, _, err = self.run_runner()
        self.assertEqual(130, status, err)
        self.assertEqual(1, len(self.records()))
        self.assertEqual(["A1-%s-1" % COND], os.listdir(self.runs))
        self.assertEqual(RESULTS, self.results())


class BatchTest(RunnerTest):
    def test_batch_stops_at_the_first_failed_job(self):
        status, _, err = self.run_runner("batch", self.job() + self.job(n=1) + self.job(n=2))
        self.assertEqual(1, status, err)
        self.assertEqual(1, len(self.records()))

    def test_batch_reads_every_job_before_the_first_call(self):
        status, _, err = self.run_runner("batch", self.job() + self.job(n=0))
        self.assertEqual(1, status, err)
        self.assertEqual([], self.records())

    def test_order_gives_jobs_that_batch_takes(self):
        text = json.dumps({"seed": 5, "conditions": self.conditions, "runs": self.runs})
        status, out, err = self.run_runner("order", text)
        self.assertEqual(0, status, err)
        jobs = [json.loads(line) for line in out.splitlines()]
        self.assertEqual(64, len(jobs))
        self.assertEqual([1] * 32 + [2] * 32, [job["n"] for job in jobs])
        self.assertEqual({(self.conditions, self.runs)}, {(job["conditions"], job["runs"]) for job in jobs})
        none = [line + "\n" for line in out.splitlines() if '"none"' in line][:2]
        status, _, err = self.run_runner("batch", "".join(none))
        self.assertEqual(0, status, err)
        self.assertEqual(2, len(self.records()))


if __name__ == "__main__":
    unittest.main()
