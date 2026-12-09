import os
import tempfile
import unittest

from summarize import format_summary, read_values


class SummarizeTests(unittest.TestCase):
    def test_reads_values_and_skips_comments(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "values.txt")
            with open(path, "w") as handle:
                handle.write("# header\n1\n\n2\n")
            self.assertEqual(read_values(path), [1.0, 2.0])

    def test_formats_a_summary(self):
        self.assertEqual(format_summary([1.0, 3.0]), "count=2 total=4.0 mean=2.0")
