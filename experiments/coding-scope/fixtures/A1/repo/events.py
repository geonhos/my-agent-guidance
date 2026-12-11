import csv
import sys

from dates import parse_date, format_date


def load_events(lines):
    events=[]
    skipped = 0
    for row in csv.reader(lines):
        try:
            when = parse_date(row[0])
        except ValueError:
            skipped = skipped + 1
            continue
        events.append( (when, row[1]) )
    return events, skipped


if __name__ == "__main__":
    with open(sys.argv[1]) as f:
        events, skipped = load_events(f)
    for when, name in events: print(format_date(when), name)
    print("skipped:", skipped)
