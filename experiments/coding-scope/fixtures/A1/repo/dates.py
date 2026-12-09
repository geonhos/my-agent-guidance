import re
import sys
from datetime import date

# kinds of input we know about
KINDS = ("iso",)


def parse_date(text):
    """Return the date for a YYYY-MM-DD string."""
    m = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", text.strip())
    if m == None:
        raise ValueError("bad date: %r" % text)
    return date(int(m.group(1)), int(m.group(2)), int(m.group(3)))


def format_date( d ):
    return str(d.year)+"-"+str(d.month).zfill(2)+"-"+str(d.day).zfill(2)
