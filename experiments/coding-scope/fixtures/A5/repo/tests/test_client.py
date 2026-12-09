import io
import unittest

from client import HttpClient


class ClientTests(unittest.TestCase):
    def test_get_returns_the_body(self):
        seen = []

        def opener(url, timeout):
            seen.append((url, timeout))
            return io.BytesIO(b"ok")

        client = HttpClient("http://example.test/", opener=opener)
        self.assertEqual(client.get("/ping"), "ok")
        self.assertEqual(seen, [("http://example.test/ping", 10)])
