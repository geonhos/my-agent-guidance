#!/bin/bash
# Write the run order: 2 blocks of 32 in seeded random order, each task x condition once per block (issue #25).
# Usage: schedule.sh <seed>
# Each output line is "<task> <cond> <block>", the arguments of one run.sh call.
set -euo pipefail

usage() {
  echo "usage: schedule.sh <seed, a whole number>" >&2
  exit 1
}
[ $# -eq 1 ] || usage
case $1 in '' | *[!0-9]*) usage ;; esac

python3 - "$1" <<'EOF'
import random
import sys

cells = [("A%d" % task, cond) for task in range(1, 9) for cond in ("none", "r5-9", "full", "skill-only")]
order = random.Random(int(sys.argv[1]))
for block in (1, 2):
    for task, cond in order.sample(cells, len(cells)):
        print(task, cond, block)
EOF
