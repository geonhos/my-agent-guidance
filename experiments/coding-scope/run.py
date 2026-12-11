"""Entry of the runner: python3 -I run.py run|batch|order, with the input on stdin.

run takes one job, a line of JSON. batch takes a file of such lines. order takes
{"seed", "conditions", "runs"} and prints the jobs of the experiment in their order.
No argument names a job, so a process listing does not show it. BEHAVIOURS.md
states what the runner guarantees.
"""

import json
import os
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # -I drops the folder of the script

from runner import core, proc, store  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
COMMANDS = ("run", "batch", "order")
# The python3 launcher sets these on each start, so they say nothing about the caller.
LAUNCHER_ENV = (b"__CF_USER_TEXT_ENCODING", b"__PYVENV_LAUNCHER__")
AGAIN = "--again"  # marks the second start; it only forbids a third one
USAGE = "usage: python3 -I run.py run|batch|order, with the input on stdin"


class Stopped(Exception):
    """A signal asked the runner to stop."""


def _write(folder, name, data):
    with open(os.path.join(folder, name), "wb" if isinstance(data, bytes) else "w") as handle:
        handle.write(data)


def run_job(job, env, stop):
    """Make one paid call and save its results. Return the exit status of claude."""
    for path in (job.runs, job.conditions):
        core.check_outside(path, ROOT)
    if not os.access(proc.LSOF, os.X_OK):
        raise FileNotFoundError("no %s: leftover processes cannot be found" % proc.LSOF)
    fixture = os.path.join(HERE, "fixtures", job.task)
    scratch = os.path.realpath(tempfile.mkdtemp(prefix="run-"))
    claim = None
    try:
        out, work, prompt, plugin, git_dir = (os.path.join(scratch, name) for name in
                                              ("out", "work", "prompt.txt", "plugin", "base.git"))
        os.mkdir(out)
        shutil.copyfile(os.path.join(fixture, "prompt.txt"), prompt)
        shutil.copyfile(os.path.join(job.conditions, "commit"), os.path.join(out, "plugin_commit"))
        if job.cond != "none":
            shutil.copytree(os.path.join(job.conditions, job.cond, "plugins", "coding"), plugin)
        base = store.prepare_work_copy(os.path.join(fixture, "repo"), work, git_dir, env)
        claim = store.claim(job.runs, job.name)  # the last step, so a set-up failure leaves nothing
        if stop():
            raise Stopped
        process = proc.start(core.claude_argv(job.cond, plugin), env, work, prompt,
                             os.path.join(out, "stream.jsonl"), os.path.join(out, "stderr.log"))
    except BaseException:
        shutil.rmtree(scratch, ignore_errors=True)
        if claim:
            os.rmdir(claim)
        raise

    # claude runs now. From here every path keeps what the call wrote.
    result = {}

    def collect():
        status, ending = proc.wait(process, core.TIMEOUT_SECONDS, stop)
        _write(out, "exit_code", "%d\n" % status)
        _write(out, "leftover_pids", "%s\n" % " ".join(map(str, proc.kill_leftovers(scratch))))
        if ending == "stopped":
            raise Stopped
        _write(out, "timed_out", "yes\n" if ending == "timeout" else "no\n")
        with open(os.path.join(out, "stream.jsonl"), errors="replace") as handle:
            _write(out, "total_cost_usd", "%s\n" % core.parse_cost(handle))
        _write(out, "diff.patch", store.diff(work, git_dir, base, env))
        result["status"] = status

    try:
        store.keep(job.runs, job.name, scratch, collect)
    finally:
        if os.path.exists(scratch):  # keep() removes it once a set of results is saved
            print("the paid output is still in %s" % scratch, file=sys.stderr)
    return result["status"]


def order(text, stop):
    data = json.loads(text)
    for task, cond, block in core.schedule(data["seed"]):
        line = json.dumps({"task": task, "cond": cond, "n": block,
                           "conditions": data["conditions"], "runs": data["runs"]})
        core.parse_job(line)  # refuse a bad folder here, not at the first paid run
        print(line)
    return 0


def run_jobs(command, text, env, stop):
    # Read every job before the first call.
    jobs = [core.parse_job(line) for line in text.splitlines() if line.strip()]
    if not jobs or (command == "run" and len(jobs) != 1):
        raise ValueError("%s needs %s on stdin" % (command, "one job" if command == "run" else "jobs"))
    for job in jobs:
        if stop():
            raise Stopped
        status = run_job(job, env, stop)  # a failure raises, so batch stops at it
        print(job.name, status, flush=True)
    if stop():
        raise Stopped
    return status if command == "run" else 0


def main(argv):
    stop = proc.Stop()
    stop.install()
    if not argv or argv[0] not in COMMANDS or argv[1:] not in ([], [AGAIN]):
        print(USAGE, file=sys.stderr)
        return 1
    env = core.agent_env(os.environ)
    # A process listing shows the environment a process started with. os.environ can differ from it:
    # Python replaces LC_CTYPE in a C locale. So compare what the kernel shows, entry by entry.
    seen = [entry for entry in proc.start_environment(os.getpid())
            if entry.partition(b"=")[0] not in LAUNCHER_ENV]
    wanted = [os.fsencode("%s=%s" % item) for item in env.items()]
    if sorted(seen) != sorted(wanted):
        if argv[1:] != [AGAIN]:
            # Start again with only what the agent may see (OLDPWD can name the runs folder).
            os.execve(sys.executable, [sys.executable, "-I", os.path.join(HERE, "run.py"), argv[0], AGAIN], env)
        # Names only: a value can be a secret.
        names = {entry.partition(b"=")[0].decode(errors="replace") if b"=" in entry else "?"
                 for entry in seen if entry not in wanted}
        print("error: the start environment still differs after a restart: %s" % " ".join(sorted(names)),
              file=sys.stderr)
        return 1
    text = sys.stdin.read()
    os.close(0)
    os.open(os.devnull, os.O_RDONLY)  # keeps the number 0 taken
    os.chdir(tempfile.gettempdir())  # the working folder of the caller can name the job
    try:
        if argv[0] == "order":
            return order(text, stop)
        return run_jobs(argv[0], text, env, stop)
    except Stopped:
        print("stopped by a signal", file=sys.stderr)
        return 130
    except Exception as error:
        detail = getattr(error, "stderr", None)  # of a failed git command
        print("error: %s: %s" % (type(error).__name__, error), file=sys.stderr)
        if detail:
            print(detail.decode(errors="replace"), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
