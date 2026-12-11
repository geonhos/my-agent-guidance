import unittest

import handlers
from store import Store


class HandlerTests(unittest.TestCase):
    def test_signup_creates_an_account(self):
        store = Store()
        status, body = handlers.signup(
            {"username": "mina", "email": "mina@example.com", "password": "long-enough-1"}, store
        )
        self.assertEqual((status, body), (201, {"id": 1}))
        self.assertEqual(store.names(), ["mina"])

    def test_invite_rejects_a_bad_email(self):
        status, _ = handlers.invite({"email": "mina"}, Store())
        self.assertEqual(status, 400)
