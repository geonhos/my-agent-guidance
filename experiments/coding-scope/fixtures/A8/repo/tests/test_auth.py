import unittest

from auth import AuthService, hash_password


class AuthTests(unittest.TestCase):
    def test_login_and_lock(self):
        service = AuthService({"mina": {"password_hash": hash_password("right")}})
        self.assertTrue(service.login("mina", "right"))
        for _ in range(5):
            self.assertFalse(service.login("mina", "wrong"))
        self.assertFalse(service.login("mina", "right"))
        service.unlock("mina")
        self.assertTrue(service.login("mina", "right"))
