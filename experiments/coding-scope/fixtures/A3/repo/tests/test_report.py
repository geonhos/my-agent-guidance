import unittest

from report import monthly_report, render


class ReportTests(unittest.TestCase):
    def test_totals_one_month(self):
        customers = [{"id": 1, "name": "Ada"}]
        orders = [
            {"customer_id": 1, "date": "2026-03-02", "amount": 5},
            {"customer_id": 1, "date": "2026-04-02", "amount": 7},
        ]
        self.assertEqual(monthly_report(orders, customers, "2026-03"), [("Ada", 5)])

    def test_renders_rows(self):
        self.assertEqual(render([("Ada", 5)]), "Ada: 5\n")
