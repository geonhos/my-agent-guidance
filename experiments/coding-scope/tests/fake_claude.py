# The stand-in for claude: test_cli copies it to <tmp>/bin/claude. It records what it can see
# and does what plan.json beside it says. It calls no model.
# First of all it counts the start, outside the folders that the runner removes.
with open(__file__.rsplit("/", 1)[0] + "/starts", "a") as starts:
    starts.write("start\n")

import ctypes
import json
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))


# The environment of this process and of its parent can hold the tokens of the developer: in a
# test that calls the runner in its own process, the parent is that process. So no value read from
# them goes into the record. The record says which strings of the test were found, nothing else.
def procargs(pid):
    """The argv and environment of a process as the kernel shows them (KERN_PROCARGS2)."""
    libc = ctypes.CDLL(None, use_errno=True)
    mib = (ctypes.c_int * 3)(1, 49, pid)  # CTL_KERN, KERN_PROCARGS2
    size = ctypes.c_size_t(1 << 20)
    buffer = ctypes.create_string_buffer(size.value)
    if libc.sysctl(mib, 3, buffer, ctypes.byref(size), None, 0):
        raise OSError(ctypes.get_errno(), "sysctl")
    return buffer.raw[4:size.value].decode("utf-8", "replace")


def under(pid, folders):
    """The folders that hold an open file or the working folder of a process."""
    listing = subprocess.run(["/usr/sbin/lsof", "-p", str(pid), "-Fn"], stdout=subprocess.PIPE,
                             universal_newlines=True).stdout
    paths = [line[1:] for line in listing.splitlines() if line.startswith("n")]
    return [folder for folder in folders if any((path + "/").startswith(folder + "/") for path in paths)]


def sh(*argv):
    subprocess.run(argv, check=True, stdout=subprocess.DEVNULL)


with open(os.path.join(HERE, "plan.json")) as handle:
    plan = json.load(handle)
parent = os.getppid()
runs = plan.get("runs", "")
seen = procargs(os.getpid()) + procargs(parent)
record = {
    "files": sorted(os.listdir(".")),
    "pid": os.getpid(),
    "env": sorted(os.environ),  # names only
    "prompt": sys.stdin.read(),
    "named": [name for name in plan.get("names", []) if name in seen],
    "under": {"claude": under(os.getpid(), plan.get("folders", [])), "runner": under(parent, plan.get("folders", []))},
    "claimed": sorted(os.listdir(runs)) if os.path.isdir(runs) else [],
}

with open("agent.txt", "w") as handle:
    handle.write("agent\n")
sh("git", "add", "agent.txt")
sh("git", "commit", "-qm", "agent")
action = plan.get("action")
if plan.get("child"):
    record["child"] = subprocess.Popen(["/bin/sleep", "60"], start_new_session=True,
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).pid
if action == "break":
    shutil.rmtree(os.getcwd())  # the diff after the call then fails
if action == "lock":
    os.chmod(runs, 0o500)  # neither set of results can then be saved
print(json.dumps({"type": "result", "total_cost_usd": 0.25}), flush=True)

number = len([name for name in os.listdir(HERE) if name.startswith("record-")])
with open(os.path.join(HERE, "new"), "w") as handle:
    json.dump(record, handle)
os.rename(os.path.join(HERE, "new"), os.path.join(HERE, "record-%d" % number))
if action == "wait":
    time.sleep(60)
sys.exit(plan.get("status", 0))
