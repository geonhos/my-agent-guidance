import json
import os
import tempfile
import unittest

from config_loader import load_config
from server import banner


class ConfigTests(unittest.TestCase):
    def test_file_values_replace_defaults(self):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "app.json")
            with open(path, "w") as handle:
                json.dump({"port": 9000}, handle)
            cfg = load_config(path)
        self.assertEqual(cfg, {"host": "localhost", "port": 9000, "debug": False})

    def test_banner(self):
        cfg = {"host": "h", "port": 1, "debug": True}
        self.assertEqual(banner(cfg), "serving on h:1 (debug)")
