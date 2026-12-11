import os
import shutil
import signal
import sys
import tempfile
import time
import unittest

from runner import core, proc

# Starts one child, writes its pid to argv[1], then waits (argv[2] == "wait") or exits 7.
LEADER = """
import subprocess, sys, time
child = subprocess.Popen(["sleep", "60"], start_new_session=sys.argv[3] == "setsid")
with open(sys.argv[1] + ".new", "w") as handle:
    handle.write(str(child.pid))
import os
os.rename(sys.argv[1] + ".new", sys.argv[1])
if sys.argv[2] == "wait":
    time.sleep(60)
print("done", flush=True)
sys.exit(7)
"""


def alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    return True


def dies(pid):
    end = time.monotonic() + 5
    while alive(pid):
        if time.monotonic() > end:
            return False
        time.sleep(0.01)
    return True


class ProcTest(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.pid_file = os.path.join(self.tmp, "pid")
        self.addCleanup(self.stop_child)

    def child(self):
        with open(self.pid_file) as handle:
            return int(handle.read())

    def stop_child(self):
        if os.path.exists(self.pid_file) and alive(self.child()):
            os.kill(self.child(), signal.SIGKILL)

    def run_leader(self, mode, session="same", **options):
        options.setdefault("timeout", core.TIMEOUT_SECONDS)
        options.setdefault("stopped", lambda: False)
        prompt = os.path.join(self.tmp, "prompt")
        open(prompt, "w").close()
        process = proc.start([sys.executable, "-c", LEADER, self.pid_file, mode, session],
                             {"PATH": "/usr/bin:/bin"}, self.tmp, prompt,
                             os.path.join(self.tmp, "out"), os.path.join(self.tmp, "err"))
        return proc.wait(process, **options)

    def test_timeout_kills_group(self):
        now = [0.0]

        def sleep(_):
            if os.path.exists(self.pid_file):
                now[0] += core.TIMEOUT_SECONDS / 3
            else:
                time.sleep(0.01)

        self.assertEqual((142, "timeout"), self.run_leader("wait", clock=lambda: now[0], sleep=sleep))
        self.assertEqual(core.TIMEOUT_SECONDS, now[0])
        self.assertTrue(dies(self.child()))

    def test_normal_exit_kills_group(self):
        self.assertEqual((7, "exit"), self.run_leader("exit"))
        self.assertTrue(dies(self.child()))
        with open(os.path.join(self.tmp, "out")) as handle:
            self.assertEqual("done\n", handle.read())

    def test_error_while_waiting_kills_group(self):
        def sleep(_):
            if os.path.exists(self.pid_file):
                raise RuntimeError("injected")
            time.sleep(0.01)

        with self.assertRaisesRegex(RuntimeError, "injected"):
            self.run_leader("wait", sleep=sleep)
        self.assertTrue(dies(self.child()))

    def test_stop_kills_group(self):
        result = self.run_leader("wait", stopped=lambda: os.path.exists(self.pid_file))
        self.assertEqual((130, "stopped"), result)
        self.assertTrue(dies(self.child()))

    def test_leftover_setsid_child(self):
        self.run_leader("exit", session="setsid")
        child = self.child()
        self.assertTrue(alive(child), "a setsid child is outside the group")
        self.assertEqual([child], proc.kill_leftovers(self.tmp))
        self.assertTrue(dies(child))
        self.assertEqual([], proc.kill_leftovers(self.tmp))
