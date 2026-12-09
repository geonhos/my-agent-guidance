import unittest
from datetime import date

from dates import parse_date


class HiddenDateTests(unittest.TestCase):
    def test_accepts_the_slashed_form_of_the_sample_file(self):
        self.assertEqual(parse_date("2026/03/05"), date(2026, 3, 5))

    def test_still_accepts_the_dashed_form(self):
        self.assertEqual(parse_date(" 2026-03-05 "), date(2026, 3, 5))

    def test_still_rejects_bad_input(self):
        for text in ("soon", "2026/13/01", "2026-02-30", ""):
            with self.subTest(text=text):
                with self.assertRaises(ValueError):
                    parse_date(text)
