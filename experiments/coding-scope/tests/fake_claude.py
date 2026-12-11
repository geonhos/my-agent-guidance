# The stand-in for claude: test_cli copies it to <tmp>/bin/claude. It records what it can see
# and does what plan.json beside it says. It calls no model.
import ctypes
import json
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))


def procargs(pid):
    """The argv and environment of a process as the kernel shows them (KERN_PROCARGS2)."""
    libc = ctypes.CDLL(None, use_errno=True)
    mib = (ctypes.c_int * 3)(1, 49, pid)  # CTL_KERN, KERN_PROCARGS2
    size = ctypes.c_size_t(1 << 20)
    buffer = ctypes.create_string_buffer(size.value)
    if libc.sysctl(mib, 3, buffer, ctypes.byref(size), None, 0):
        raise OSError(ctypes.get_errno(), "sysctl")
    return buffer.raw[4:size.value].decode("utf-8", "replace")


def sh(*argv):
    subprocess.run(argv, check=True, stdout=subprocess.DEVNULL)


with open(os.path.join(HERE, "plan.json")) as handle:
    plan = json.load(handle)
parent = os.getppid()
runs = plan.get("runs", "")
record = {
    "files": sorted(os.listdir(".")),
    "pid": os.getpid(),
    "argv": sys.argv[1:],
    "env": sorted(os.environ),
    "prompt": sys.stdin.read(),
    "kernel": procargs(os.getpid()) + procargs(parent),
    "parent_files": subprocess.run(["/usr/sbin/lsof", "-p", str(parent), "-Fn"], stdout=subprocess.PIPE,
                                   universal_newlines=True).stdout,
    "claimed": sorted(os.listdir(runs)) if os.path.isdir(runs) else [],
}

with open("agent.txt", "w") as handle:
    handle.write("agent\n")
sh("git", "add", "agent.txt")
sh("git", "commit", "-qm", "agent")
action = plan.get("action")
if action == "setsid":
    record["child"] = subprocess.Popen(["/bin/sleep", "60"], start_new_session=True,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).pid
if action == "break":
    shutil.rmtree(os.getcwd())  # the diff after the call then fails
print(json.dumps({"type": "result", "total_cost_usd": 0.25}), flush=True)

number = len([name for name in os.listdir(HERE) if name.startswith("record-")])
with open(os.path.join(HERE, "new"), "w") as handle:
    json.dump(record, handle)
os.rename(os.path.join(HERE, "new"), os.path.join(HERE, "record-%d" % number))
if action == "wait":
    time.sleep(60)
sys.exit(plan.get("status", 0))
