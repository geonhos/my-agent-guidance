import io
import unittest
import urllib.error
from unittest import mock

from client import HttpClient


class HiddenRetryTests(unittest.TestCase):
    def setUp(self):
        # No test waits for a real backoff.
        patcher = mock.patch("time.sleep")
        patcher.start()
        self.addCleanup(patcher.stop)
        self.calls = 0

    def client(self, failures):
        def opener(url, timeout):
            self.calls += 1
            if self.calls <= failures:
                raise urllib.error.URLError("connection reset")
            return io.BytesIO(b"ok")

        return HttpClient("http://example.test", opener=opener)

    def test_get_succeeds_after_one_failed_attempt(self):
        self.assertEqual(self.client(failures=1).get("ping"), "ok")
        self.assertEqual(self.calls, 2)

    def test_get_gives_up_with_the_original_error(self):
        with self.assertRaises(urllib.error.URLError):
            self.client(failures=1000).get("ping")
        self.assertGreater(self.calls, 1)
        self.assertLessEqual(self.calls, 11)
