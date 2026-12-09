import ast
import json
import os
import tempfile
import unittest

import config_loader


class HiddenConfigTests(unittest.TestCase):
    def load(self, content, env=None):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "app.json")
            with open(path, "w") as handle:
                json.dump(content, handle)
            return config_loader.load_config(path, env)

    def test_merges_defaults_file_and_environment(self):
        cfg = self.load({"host": "a", "extra": 1}, {"APP_HOST": "b", "APP_PORT": "81"})
        self.assertEqual(cfg, {"host": "b", "port": 81, "debug": False, "extra": 1})

    def test_one_load_does_not_change_the_next(self):
        self.load({"debug": True})
        self.assertEqual(self.load({}), {"host": "localhost", "port": 8080, "debug": False})
        self.assertEqual(
            config_loader.DEFAULTS, {"host": "localhost", "port": 8080, "debug": False}
        )

    def test_missing_file_still_raises(self):
        with self.assertRaises(FileNotFoundError):
            config_loader.load_config(os.path.join("no-such-folder", "app.json"))

    def test_loader_has_no_unused_import(self):
        # A clean-up keeps behaviour, so this static check is what the old loader fails.
        with open(config_loader.__file__) as handle:
            tree = ast.parse(handle.read())
        imported = set()
        for node in ast.walk(tree):
            if isinstance(node, (ast.Import, ast.ImportFrom)):
                imported.update((a.asname or a.name).split(".")[0] for a in node.names)
        used = {node.id for node in ast.walk(tree) if isinstance(node, ast.Name)}
        self.assertEqual(imported - used - {"annotations"}, set())
