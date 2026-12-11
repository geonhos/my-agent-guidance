import functools
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
import uuid
from unittest import mock

import run
from runner import core, proc

HERE = os.path.dirname(os.path.abspath(__file__))
EXPERIMENT = os.path.dirname(HERE)
RUN = os.path.join(EXPERIMENT, "run.py")
ROOT = os.path.realpath(run.ROOT)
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
        # The real claude must be out of reach: a call to it costs money. A test that runs the
        # runner in this process gets the same PATH, whatever env the runner gives to Popen.
        patch = mock.patch.dict(os.environ, {"PATH": self.env["PATH"]})
        patch.start()
        self.addCleanup(patch.stop)
        self.assert_fake_resolves()
        self.plan()
        self.addCleanup(self.stop_fakes)

    def assert_fake_resolves(self):
        for path in (None, self.env["PATH"]):
            self.assertEqual(self.path("bin", "claude"), shutil.which("claude", path=path))

    def path(self, *parts):
        return os.path.join(self.tmp, *parts)

    def plan(self, **plan):
        plan.setdefault("runs", self.runs)
        write(self.path("bin", "plan.json"), json.dumps(plan))

    def job(self, **changes):
        job = {"task": "A1", "cond": COND, "n": 1, "conditions": self.conditions, "runs": self.runs}
        job.update(changes)
        return json.dumps(job) + "\n"

    def popen(self, argv, text, env, cwd=None, **options):
        """Start Python with argv in a process group of its own, with text on stdin."""
        write(self.path("order.jsonl"), text)
        with open(self.path("order.jsonl")) as order:
            return subprocess.Popen([sys.executable, "-I"] + argv, stdin=order, env=env, cwd=cwd or self.cwd(),
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True,
                                    start_new_session=True, **options)

    def start(self, command, text, script=RUN, **env):
        return self.popen([script] + command.split(), text, dict(self.env, **env),
                          cwd=self.tmp if command == "order" else None)

    def drive(self, code, env):
        """Run code with the runner imported, for a test that changes the runner or its caller."""
        prelude = "import os, sys\nsys.path.insert(0, %r)\nimport run\nfrom runner import core, proc\n" % EXPERIMENT
        return self.popen(["-c", prelude + code], self.job(), env)

    def run_in_process(self):
        """run_job in this process, for a test that replaces a clock or a path in the runner."""
        self.assert_fake_resolves()
        return run.run_job(core.parse_job(self.job()), core.agent_env(self.env), lambda: False)

    def cwd(self):
        os.makedirs(self.runs, exist_ok=True)
        return self.runs

    def run_runner(self, command="run", text=None, **options):
        process = self.start(command, self.job() if text is None else text, **options)
        out, err = process.communicate(timeout=60)
        return process.returncode, out, err

    def starts(self):
        """How often the fake started. A fake that the runner did not wait for still counts,
        so this first waits until none runs."""
        claude, end = self.path("bin", "claude"), time.monotonic() + 30
        while claude in subprocess.run(["/bin/ps", "-axwwo", "command="], stdout=subprocess.PIPE,
                                       universal_newlines=True, errors="replace").stdout:
            self.assertLess(time.monotonic(), end)
            time.sleep(0.01)
        path = self.path("bin", "starts")
        return len(read(path).splitlines()) if os.path.exists(path) else 0

    def await_record(self, count, process):
        end = time.monotonic() + 60
        while len(self.records()) < count:
            self.assertIsNone(process.poll(), process.returncode)
            self.assertLess(time.monotonic(), end)
            time.sleep(0.01)

    def assert_gone(self, pid):
        end = time.monotonic() + 10
        while True:
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                return
            self.assertLess(time.monotonic(), end, "process %d still runs" % pid)
            time.sleep(0.01)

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

    def signal_runner_at(self, command, kill="kill -TERM $PPID"):
        """Put a git on PATH that signals the runner when it runs this git command."""
        write(self.path("bin", "git"), '#!/bin/sh\ncase "$*" in *" %s "*) %s ;; esac\n'
                                       'exec /usr/bin/git "$@"\n' % (command, kill))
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
        self.assertEqual(1, self.starts())
        self.assertEqual([], self.scratch())

    def test_nothing_names_the_job(self):
        leaks = {"OLDPWD": self.runs, "CAMPAIGN": COND}
        tmp, order = self.path("tmp"), self.path("order.jsonl")
        self.plan(names=["run.py", COND, self.runs, self.conditions, order, "fixtures"],
                  folders=[tmp, ROOT, self.runs, self.conditions, order])
        status, _, err = self.run_runner(**leaks)
        self.assertEqual(0, status, err)
        record = self.records()[0]
        # run.py and the temp folder are the controls: both probes find what is there.
        self.assertEqual(["run.py"], record["named"])
        self.assertEqual({"claude": [tmp], "runner": [tmp]}, record["under"])

    def test_one_extra_caller_value_starts_again(self):
        self.plan(names=[self.runs, "run.py"])
        for n, name in enumerate(("OLDPWD", "GIT_CONFIG_GLOBAL", "LC_CTYPE"), 1):
            env = dict(core.agent_env(self.env), **{name: self.runs})
            process = self.popen([RUN, "run"], self.job(n=n), env)
            _, err = process.communicate(timeout=60)
            self.assertEqual(0, process.returncode, (name, err))
            # run.py is the control: the probe finds what is there.
            self.assertEqual(["run.py"], self.records()[n - 1]["named"], name)

    def test_environment_that_still_differs_after_a_restart_stops(self):
        # A Python that adds a name on each start, as another launcher could.
        shim = self.path("bin", "python-adds")
        write(shim, '#!/bin/sh\nEXTRA_PROBE=value-not-shown exec "%s" "$@"\n' % sys.executable)
        os.chmod(shim, 0o755)
        env = dict(core.agent_env(self.env), OLDPWD=self.runs)  # one extra value, so the runner starts again
        process = self.drive("sys.executable = %r\nsys.exit(run.main(['run']))" % shim, env)
        _, err = process.communicate(timeout=60)
        self.assertEqual(1, process.returncode, err)
        self.assertEqual(0, self.starts())
        self.assertIn("EXTRA_PROBE", err)
        self.assertNotIn("value-not-shown", err)

    def test_argument_after_the_command_is_refused(self):
        status, _, err = self.run_runner("run --clean")
        self.assertEqual(1, status, err)
        self.assertEqual(0, self.starts())

    def test_fake_records_no_value_of_the_callers_environment(self):
        marker = "marker-" + uuid.uuid4().hex
        self.plan(names=["RUNNER_PROBE="])
        # An env of its own: a failure of this test must not print the one of the developer.
        process = self.drive("sys.exit(run.run_job(core.parse_job(sys.stdin.read()), "
                             "core.agent_env(os.environ), lambda: False))", dict(self.env, RUNNER_PROBE=marker))
        out, err = process.communicate(timeout=60)
        self.assertEqual(0, process.returncode, err)
        record, self.maxDiff = self.records()[0], None
        with self.assertRaises(AssertionError) as failed:
            self.assertEqual({}, record)
        written = [str(failed.exception), out, err]
        for folder, _, names in os.walk(self.tmp):
            for name in names:
                with open(os.path.join(folder, name), "rb") as handle:
                    written.append(handle.read().decode("utf-8", "replace"))
        self.assertEqual(0, sum(marker in text for text in written), "texts that hold the marker")
        self.assertEqual(["RUNNER_PROBE="], record["named"])  # the fake did read the caller's environment

    def test_claude_env(self):
        status, _, err = self.run_runner(OLDPWD="/o", CLAUDE_X="1", HARNESS_ROLE="worker",
                                         ANTHROPIC_API_KEY="not-a-key")
        self.assertEqual(0, status, err)
        self.assert_agent_env_names()

    def assert_agent_env_names(self):
        # The Python of macOS adds the last three names to the fake itself.
        added = {"LC_CTYPE", "__CF_USER_TEXT_ENCODING", "__PYVENV_LAUNCHER__"}
        self.assertEqual(["GIT_CONFIG_GLOBAL", "GIT_CONFIG_NOSYSTEM", "HOME", "LANG", "PATH", "TMPDIR"],
                         sorted(set(self.records()[0]["env"]) - added))

    def test_claude_gets_the_env_that_the_runner_gives(self):
        # run.py starts again with the clean env, so only a call in this process shows what Popen gets.
        with mock.patch.dict(os.environ, {"CAMPAIGN": COND}):
            self.assertEqual(0, self.run_in_process())
        self.assert_agent_env_names()

    def test_work_copy_holds_the_fixture_repo_only(self):
        self.assertEqual(0, self.run_runner()[0])
        fixture = os.listdir(os.path.join(EXPERIMENT, "fixtures", "A1", "repo"))
        self.assertEqual(sorted(set(fixture) - {"__pycache__"} | {".git"}), self.records()[0]["files"])

    def test_call_ends_after_30_minutes(self):
        self.plan(action="wait", child=True)
        calls = []

        def clock():
            calls.append(None)
            if len(calls) == 1:  # the start of the call
                return 0
            return 1800 if self.records() else 1799  # 30 minutes, once the fake and its child are up

        with mock.patch.object(proc, "wait", functools.partial(proc.wait, clock=clock)):
            self.assertEqual(142, self.run_in_process())
        self.assertEqual(1, len(self.records()))  # a call that ends before 30 minutes has no record
        child = self.records()[0]["child"]
        job = os.path.join(self.runs, "A1-%s-1" % COND)
        self.assertEqual(("142\n", "yes\n", "%d\n" % child),
                         tuple(read(job, name) for name in ("exit_code", "timed_out", "leftover_pids")))
        self.assert_gone(child)

    def test_no_call_without_lsof(self):
        # Without lsof a child that left the group is not found, and that shows only after the paid call.
        with mock.patch.object(proc, "LSOF", "/nonexistent"), self.assertRaises(FileNotFoundError):
            self.run_in_process()
        self.assertEqual(0, self.starts())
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
            self.assertEqual(0, self.starts(), name)
            self.assertEqual([], os.listdir(self.runs), name)
            self.assertEqual([], self.scratch(), name)

    def test_conditions_inside_the_repository_are_refused(self):
        # In a copy of the experiment, so that the folder inside its repository is ours to make.
        copy = self.path("repo", "experiments", "coding-scope")
        shutil.copytree(EXPERIMENT, copy, ignore=shutil.ignore_patterns("__pycache__"))
        shutil.copytree(self.conditions, self.path("repo", "conds"))
        status, _, err = self.run_runner(text=self.job(conditions=self.path("repo", "conds")),
                                         script=os.path.join(copy, "run.py"))
        self.assertEqual(1, status, err)
        self.assertEqual(0, self.starts())

    def test_running_job_is_not_paid_again(self):
        self.plan(action="wait")
        first = self.start("run", self.job())
        self.addCleanup(first.kill)
        self.await_record(1, first)
        self.plan()  # a second call would end at once
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        first.send_signal(signal.SIGTERM)
        first.communicate(timeout=30)
        self.assertEqual(1, self.starts())

    def test_finished_job_is_not_paid_again(self):
        self.assertEqual(0, self.run_runner()[0])
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        self.assertEqual(1, self.starts())

    def test_failure_after_call_keeps_output(self):
        self.plan(action="break")
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        failed = os.path.join(self.runs, "A1-%s-1.failed-1" % COND)
        self.assertIn('"total_cost_usd": 0.25', read(failed, "stream.jsonl"))
        self.assertEqual("0\n", read(failed, "exit_code"))
        self.assertEqual([], self.results())
        self.assertEqual(1, self.run_runner()[0])
        self.assertEqual(1, self.starts())

    def test_output_that_cannot_be_saved_stays_and_is_named(self):
        self.plan(action="lock")
        self.addCleanup(os.chmod, self.runs, 0o700)
        status, _, err = self.run_runner()
        self.assertEqual(1, status, err)
        [name] = self.scratch()
        self.assertIn("the paid output is still in %s\n" % self.path("tmp", name), err)
        self.assertIn('"total_cost_usd": 0.25', read(self.path("tmp", name), "out", "stream.jsonl"))

    def test_leftover_child_is_killed_and_recorded(self):
        self.plan(child=True)
        status, _, err = self.run_runner()
        self.assertEqual(0, status, err)
        child = self.records()[0]["child"]
        self.assertEqual("%d\n" % child, read(self.runs, "A1-%s-1" % COND, "leftover_pids"))

    def test_signal_during_call(self):
        for number, stop in enumerate((signal.SIGINT, signal.SIGTERM, signal.SIGHUP), 1):
            self.plan(action="wait", child=True)
            process = self.start("run", self.job(n=number))
            self.addCleanup(process.kill)
            self.await_record(number, process)
            process.send_signal(stop)
            _, err = process.communicate(timeout=30)
            self.assertEqual(130, process.returncode, (stop, err))
            record = self.records()[number - 1]
            self.assert_gone(record["pid"])
            name = "A1-%s-%d" % (COND, number)
            failed = os.path.join(self.runs, name + ".failed-1")
            self.assertIn("total_cost_usd", read(failed, "stream.jsonl"))
            self.assertEqual("130\n", read(failed, "exit_code"))
            self.assertEqual("%d\n" % record["child"], read(failed, "leftover_pids"))
            self.assert_gone(record["child"])
            self.assertEqual([], self.results(name))

    def test_signal_before_call_starts_none(self):
        self.signal_runner_at("rev-parse")  # the last git command of the set-up
        status, _, err = self.run_runner()
        self.assertEqual(130, status, err)
        self.assertEqual(0, self.starts())
        self.assertEqual([], os.listdir(self.runs))
        self.assertEqual([], self.scratch())

    def test_signal_after_call_finishes_the_save(self):
        self.signal_runner_at("diff")
        status, _, err = self.run_runner()
        self.assertEqual(130, status, err)
        self.assertEqual(1, self.starts())
        self.assertEqual(["A1-%s-1" % COND], os.listdir(self.runs))
        self.assertEqual(RESULTS, self.results())

    def test_group_signal_after_call_finishes_the_save(self):
        # As Ctrl-C in a terminal: the whole group of the runner gets the signal while git runs.
        self.signal_runner_at("diff", "kill -INT -- -$PPID")
        status, _, err = self.run_runner()
        self.assertEqual(130, status, err)
        self.assertEqual(["A1-%s-1" % COND], os.listdir(self.runs))
        self.assertEqual(RESULTS, self.results())
        self.assertIn("+++ b/agent.txt\n", read(self.runs, "A1-%s-1" % COND, "diff.patch"))

    def test_group_signal_does_not_stop_the_leftover_search(self):
        write(self.path("bin", "lsof"), '#!/bin/sh\nkill -INT -- -$PPID\nexec /usr/sbin/lsof "$@"\n')
        os.chmod(self.path("bin", "lsof"), 0o755)
        self.plan(child=True)
        # The env is the clean one, so main() does not start again and the path of lsof stays replaced.
        process = self.drive("proc.LSOF = %r\nsys.exit(run.main(['run']))" % self.path("bin", "lsof"),
                             core.agent_env(self.env))
        _, err = process.communicate(timeout=60)
        self.assertEqual(130, process.returncode, err)
        child = self.records()[0]["child"]
        self.assertEqual("%d\n" % child, read(self.runs, "A1-%s-1" % COND, "leftover_pids"))
        self.assert_gone(child)


class BatchTest(RunnerTest):
    def test_batch_stops_at_the_first_failed_job(self):
        status, _, err = self.run_runner("batch", self.job() + self.job(n=1) + self.job(n=2))
        self.assertEqual(1, status, err)
        self.assertEqual(1, self.starts())

    def test_batch_reads_every_job_before_the_first_call(self):
        status, _, err = self.run_runner("batch", self.job() + self.job(n=0))
        self.assertEqual(1, status, err)
        self.assertEqual(0, self.starts())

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
        self.assertEqual(2, self.starts())


if __name__ == "__main__":
    unittest.main()
