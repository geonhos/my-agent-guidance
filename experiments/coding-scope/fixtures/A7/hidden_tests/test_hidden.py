import os
import subprocess
import sys
import tempfile
import unittest

import summarize


def run(path):
    return subprocess.run(
        [sys.executable, summarize.__file__, path],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        universal_newlines=True,
    )


class HiddenMissingFileTests(unittest.TestCase):
    def test_missing_file_fails_with_a_message_and_no_traceback(self):
        with tempfile.TemporaryDirectory() as folder:
            result = run(os.path.join(folder, "absent.txt"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("absent.txt", result.stderr)
        self.assertNotIn("Traceback", result.stderr)

    def test_existing_file_is_still_summarized(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "values.txt")
            with open(path, "w") as handle:
                handle.write("1\n3\n")
            result = run(path)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout, "count=2 total=4.0 mean=2.0\n")
