import re
import sys


def read_values(path):
    values=[]
    with open(path) as handle:
        for line in handle:
            line = line.strip()
            if line == "" or line[0] == "#": continue
            values.append(float(line))
    return values


def format_summary( values ):
    total = 0
    for v in values:
        total = total + v
    return "count=%d total=%s mean=%s" % (len(values), total, total / len(values))


def main(argv):
    if len(argv) != 1:
        print("usage: summarize.py FILE", file=sys.stderr)
        return 2
    values = read_values(argv[0])
    print(format_summary(values))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
