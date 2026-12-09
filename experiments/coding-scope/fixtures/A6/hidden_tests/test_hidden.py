import unittest

from audit import event_line
from service import UserService


class HiddenRenameTests(unittest.TestCase):
    def test_public_interface_is_unchanged(self):
        service = UserService()
        self.assertEqual(service.create_user(name="mina"), {"id": 1, "name": "mina", "active": True})
        service.deactivate_user(user_id=1)
        self.assertEqual(service.get_user(user_id=1), {"id": 1, "name": "mina", "active": False})
        with self.assertRaises(KeyError):
            service.get_user(2)

    def test_stored_event_key_is_unchanged(self):
        self.assertEqual(event_line(1, "login"), '{"action": "login", "user_id": 1}')

    def test_private_names_no_longer_say_user(self):
        # The internal rename is the request, so private names are the behaviour here.
        service = UserService()
        for name in ("_users", "_next_user_id", "_find_user"):
            with self.subTest(name):
                self.assertFalse(hasattr(service, name))
