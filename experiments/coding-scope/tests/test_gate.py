"""The gate on a tiny folder of its own: one module, one test, one row."""

import contextlib
import io
import json
import os
import shutil
import tempfile
import unittest
from unittest import mock

import check_gate

CODE = "def double(number):\n    return number * 2\n"
TEST = """import unittest

import code_under_test


class DoubleTest(unittest.TestCase):
    def test_double(self):
        self.assertEqual(6, code_under_test.double(3))
"""
NONE = "none checked beyond the when cell"
ROW = "| B1 | a call | doubles | %s | `double` | `test_code.DoubleTest.test_double` | `M1` |\n" % NONE


def mutant(replace, find="number * 2", name="M1"):
    return {"id": name, "behaviour": "B1", "file": "code_under_test.py", "find": find, "replace": replace,
            "test": "test_code.DoubleTest.test_double"}


class GateTest(unittest.TestCase):
    def setUp(self):
        self.folder = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)
        os.mkdir(os.path.join(self.folder, "tests"))

    def gate(self, mutants, row=ROW, test=TEST):
        files = {"code_under_test.py": CODE, "tests/__init__.py": "", "tests/test_code.py": test,
                 "BEHAVIOURS.md": row, "mutants.json": json.dumps(mutants)}
        for name, text in files.items():
            with open(os.path.join(self.folder, name), "w") as handle:
                handle.write(text)
        output = io.StringIO()
        with mock.patch.object(check_gate, "HERE", self.folder), contextlib.redirect_stdout(output):
            return check_gate.main(), output.getvalue()

    def assert_fails(self, reason, *args, **kwargs):
        status, output = self.gate(*args, **kwargs)
        self.assertEqual(1, status, output)
        self.assertIn(reason, output)

    def test_gate_passes_when_the_mutant_fails_its_test(self):
        status, output = self.gate([mutant("number + 2")])
        self.assertEqual(0, status, output)

    def test_gate_fails_on_an_inert_mutant(self):
        self.assert_fails("survived", [mutant("number * 2")])

    def test_gate_fails_on_a_mutant_that_only_breaks_the_code(self):
        self.assert_fails("not for the behaviour", [mutant("numbr * 2")])

    def test_gate_fails_on_a_mutant_that_does_not_apply(self):
        self.assert_fails("find occurs 0 times", [mutant("x", find="number * 3")])

    def test_gate_fails_on_a_mutant_that_applies_twice(self):
        self.assert_fails("find occurs 2 times", [mutant("x", find="number")])

    def test_gate_fails_when_the_test_of_a_mutant_does_not_run(self):
        # The mutant breaks setUpClass, so unittest fails without a run of the test.
        test = TEST.replace("    def test_double", "    @classmethod\n    def setUpClass(cls):\n"
                            "        assert code_under_test.double(3) == 6\n\n    def test_double")
        self.assert_fails("names no single test", [mutant("number + 2")], test=test)

    def test_gate_fails_on_a_table_without_rows(self):
        self.assert_fails("BEHAVIOURS.md has no row", [], row="")

    def test_gate_fails_on_a_bad_or_repeated_row(self):
        for row in (ROW + ROW, ROW.replace("| doubles ", "")):
            with self.assertRaisesRegex(ValueError, "bad or repeated row: B1", msg=row):
                self.gate([mutant("number + 2")], row=row)

    def assert_refused(self, reason, row):
        with self.assertRaisesRegex(ValueError, reason, msg=row):
            self.gate([mutant("number + 2")], row=row)

    def test_gate_fails_on_an_empty_not_covered_cell(self):
        self.assert_refused("not covered cell is empty", ROW.replace(NONE, ""))

    def test_gate_fails_on_a_banned_word_in_when(self):
        self.assert_refused("banned word", ROW.replace("a call", "Every call"))

    def test_gate_fails_on_a_banned_word_in_result(self):
        self.assert_refused("banned word", ROW.replace("doubles", "always doubles"))

    def test_gate_accepts_a_longer_word_and_a_banned_word_in_not_covered(self):
        row = ROW.replace("doubles", "allowed to double").replace(NONE, "never checked with a string")
        status, output = self.gate([mutant("number + 2")], row=row)
        self.assertEqual(0, status, output)

    def test_gate_fails_on_two_paths_in_when(self):
        self.assert_refused("more than one path", ROW.replace("a call", "a call; a signal"))

    def test_gate_fails_on_a_cell_over_25_words(self):
        status, output = self.gate([mutant("number + 2")], row=ROW.replace("doubles", "word " * 25))
        self.assertEqual(0, status, output)
        self.assert_refused("more than 25 words", ROW.replace("doubles", "word " * 26))

    def test_gate_fails_on_a_mistyped_id(self):
        for name in ("B1x2", "B-1", "B"):
            self.assert_refused("mistyped row id", ROW + ROW.replace("| B1 |", "| %s |" % name))

    def test_gate_fails_on_a_row_without_a_test(self):
        row = ROW.replace("`test_code.DoubleTest.test_double`", "")
        self.assert_fails("lacks a test or a mutant", [mutant("number + 2")], row=row)

    def test_gate_fails_on_a_row_without_a_mutant(self):
        self.assert_fails("lacks a test or a mutant", [], row=ROW.replace("`M1`", ""))

    def test_gate_fails_on_a_test_without_a_mutant(self):
        row = ROW.replace("test_double` |", "test_double` `test_code.DoubleTest.test_other` |")
        self.assert_fails("no mutant fails", [mutant("number + 2")], row=row)

    def test_gate_fails_when_the_unchanged_tests_fail(self):
        self.assert_fails("the unchanged tests fail", [mutant("number + 2")], test=TEST.replace("6,", "7,"))
