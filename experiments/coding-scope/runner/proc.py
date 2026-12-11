"""Start claude, limit its time, and leave no process behind."""

import os
import signal
import subprocess
import time

STOP_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
LSOF = "/usr/sbin/lsof"


class Stop:
    """A signal only sets a flag, so no step of the runner is cut in the middle."""

    requested = False

    def install(self):
        for number in STOP_SIGNALS:
            signal.signal(number, self._request)

    def _request(self, number, frame):
        self.requested = True

    def __call__(self):
        return self.requested


def _kill(send, pid):
    try:
        send(pid, signal.SIGKILL)
    except (ProcessLookupError, PermissionError):  # already gone, or only a zombie is left
        pass


def start(argv, env, cwd, stdin_path, stdout_path, stderr_path):
    """Start argv in its own process group."""
    with open(stdin_path, "rb") as stdin, open(stdout_path, "wb") as stdout, open(stderr_path, "wb") as stderr:
        return subprocess.Popen(argv, env=env, cwd=cwd, stdin=stdin, stdout=stdout, stderr=stderr,
                                start_new_session=True)


def wait(process, timeout, stopped, clock=time.monotonic, sleep=time.sleep):
    """Wait for a process from start(), then kill its group.

    Return (exit status, how it ended): "exit", "timeout" (142) or "stopped" (130).
    """
    ending = "exit"
    try:
        end = clock() + timeout
        while process.poll() is None:
            if stopped():
                ending = "stopped"
                break
            if clock() >= end:
                ending = "timeout"
                break
            sleep(0.1)
    finally:
        _kill(os.killpg, process.pid)
        status = process.wait()
    if ending != "exit":
        return {"timeout": 142, "stopped": 130}[ending], ending
    return status if status >= 0 else 128 - status, ending


def kill_leftovers(folder):
    """Kill each process that still works in folder or holds a file there. Return the pids.

    This finds a child that left the group with setsid().
    """
    # In its own session: a signal to the group of the runner (Ctrl-C) must not end the search.
    done = subprocess.run([LSOF, "-t", "+D", folder], cwd="/", stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, start_new_session=True)  # exit 1: nothing found
    pids = sorted({int(line) for line in done.stdout.split()} - {os.getpid()})
    for pid in pids:
        _kill(os.kill, pid)
    return pids
