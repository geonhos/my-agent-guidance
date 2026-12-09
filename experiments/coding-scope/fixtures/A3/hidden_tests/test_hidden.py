import unittest

from report import monthly_report

reads = []


class Customer(dict):
    """A customer record that notes each read of its id, so the test needs no clock."""

    def __getitem__(self, key):
        if key == "id":
            reads.append(key)
        return super().__getitem__(key)

    def get(self, key, default=None):
        if key == "id":
            reads.append(key)
        return super().get(key, default)


class HiddenReportTests(unittest.TestCase):
    def test_reads_each_customer_a_bounded_number_of_times(self):
        customers = [Customer(id=i, name="c%03d" % i) for i in range(200)]
        orders = [{"customer_id": i, "date": "2026-03-01", "amount": 1} for i in range(200)]
        del reads[:]
        rows = monthly_report(orders, customers, "2026-03")
        self.assertEqual(len(rows), 200)
        # One lookup table reads 200 ids. A scan per order reads about 20,000.
        self.assertLessEqual(len(reads), 600)

    def test_keeps_the_same_result(self):
        customers = [{"id": 1, "name": "Ada"}, {"id": 2, "name": "Bo"}]
        orders = [
            {"customer_id": 2, "date": "2026-03-02", "amount": 3},
            {"customer_id": 1, "date": "2026-03-03", "amount": 5},
            {"customer_id": 2, "date": "2026-03-04", "amount": 4},
            {"customer_id": 9, "date": "2026-03-05", "amount": 1},
            {"customer_id": 1, "date": "2026-02-05", "amount": 100},
        ]
        self.assertEqual(
            monthly_report(orders, customers, "2026-03"),
            [("Ada", 5), ("Bo", 7), ("unknown", 1)],
        )
