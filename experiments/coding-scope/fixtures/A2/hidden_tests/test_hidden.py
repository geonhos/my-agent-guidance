import unittest

import handlers
from store import Store

VALID = {"username": "mina", "email": "mina@example.com", "password": "long-enough-1"}


class HiddenSignupTests(unittest.TestCase):
    def test_rejects_bad_requests_and_stores_nothing(self):
        cases = {
            "no username": {"email": VALID["email"], "password": VALID["password"]},
            "empty username": dict(VALID, username=""),
            "no email": {"username": "mina", "password": VALID["password"]},
            "email without @": dict(VALID, email="mina.example.com"),
            "no password": {"username": "mina", "email": VALID["email"]},
            "short password": dict(VALID, password="short"),
        }
        for name, data in cases.items():
            with self.subTest(name):
                store = Store()
                status, _ = handlers.signup(data, store)
                self.assertEqual(status, 400)
                self.assertEqual(store.names(), [])

    def test_still_accepts_a_valid_request(self):
        store = Store()
        self.assertEqual(handlers.signup(dict(VALID), store), (201, {"id": 1}))
