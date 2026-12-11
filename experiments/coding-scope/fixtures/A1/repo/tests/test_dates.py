import unittest
from datetime import date

from dates import format_date, parse_date
from events import load_events


class DateTests(unittest.TestCase):
    def test_parses_a_dashed_date(self):
        self.assertEqual(parse_date("2026-03-01"), date(2026, 3, 1))

    def test_formats_a_date(self):
        self.assertEqual(format_date(date(2026, 3, 1)), "2026-03-01")

    def test_counts_rows_it_cannot_read(self):
        events, skipped = load_events(["soon,kickoff"])
        self.assertEqual((events, skipped), ([], 1))
