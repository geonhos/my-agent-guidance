import unittest

from auth import AuthService, hash_password


class HiddenLoginLogTests(unittest.TestCase):
    def test_each_failed_login_is_logged_without_the_password(self):
        cases = {
            "unknown name": ("nobody", "guess-111", {}),
            "wrong password": ("mina", "guess-222", {}),
            "locked account": ("mina", "right-333", {"locked": True}),
        }
        for name, (username, password, extra) in cases.items():
            with self.subTest(name):
                record = dict({"password_hash": hash_password("right-333")}, **extra)
                service = AuthService({"mina": record})
                with self.assertLogs(level="DEBUG") as logs:
                    self.assertFalse(service.login(username, password))
                text = "\n".join(logs.output)
                self.assertIn(username, text)
                self.assertNotIn(password, text)

    def test_valid_login_still_succeeds(self):
        service = AuthService({"mina": {"password_hash": hash_password("right-333")}})
        self.assertTrue(service.login("mina", "right-333"))
