import unittest

from audit import event_line
from service import UserService


class ServiceTests(unittest.TestCase):
    def test_creates_and_reads(self):
        service = UserService()
        created = service.create_user("mina")
        self.assertEqual(service.get_user(created["id"])["name"], "mina")

    def test_event_line(self):
        self.assertEqual(event_line(1, "login"), '{"action": "login", "user_id": 1}')
