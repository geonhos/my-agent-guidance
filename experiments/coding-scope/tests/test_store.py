import os
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

from runner import core, store

ENV = core.agent_env(os.environ)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)


def read(path):
    with open(path) as handle:
        return handle.read()


def git(work, *args):
    return subprocess.run(["git", "-C", work] + list(args), env=ENV, check=True,
                          stdout=subprocess.PIPE, universal_newlines=True).stdout


class TempTest(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)

    def path(self, *parts):
        return os.path.join(self.tmp, *parts)


class WorkCopyTest(TempTest):
    def setUp(self):
        super().setUp()
        write(self.path("fixture", "repo", "pkg", "code.py"), "one\n")
        write(self.path("fixture", "repo", "pkg", "__pycache__", "code.pyc"), "x")
        write(self.path("fixture", "hidden_tests", "test_hidden.py"), "x")
        self.base = store.prepare_work_copy(
            self.path("fixture", "repo"), self.path("work"), self.path("private.git"), ENV)

    def test_prepare_work_copy(self):
        work = self.path("work")
        found = sorted(os.path.relpath(os.path.join(root, name), work)
                       for root, dirs, files in os.walk(work) if ".git" not in root.split(os.sep)
                       for name in files + [d for d in dirs if d == "__pycache__"])
        self.assertEqual(["pkg/code.py"], found)
        self.assertEqual("dev dev@example.com initial commit\n", git(work, "log", "--format=%an %ae %s"))
        self.assertEqual(self.base, git(work, "rev-parse", "HEAD").strip())
        self.assertFalse(os.path.exists(self.path("work", ".git", "hooks")))
        for key, value in (("core.hooksPath", "/dev/null"), ("commit.gpgsign", "false")):
            self.assertEqual(value + "\n", git(work, "config", "--local", key))

    def test_diff_includes_agent_commits(self):
        work = self.path("work")
        write(self.path("work", "pkg", "code.py"), "two\n")
        git(work, "commit", "-qam", "agent")
        write(self.path("work", "pkg", "new.py"), "new\n")
        # Code the agent wrote can edit .git/config: no program named there may run for the diff.
        ran = self.path("ran")
        git(work, "config", "core.fsmonitor", "touch %s; false" % ran)
        git(work, "config", "filter.x.clean", "touch %s; cat" % ran)
        write(self.path("work", ".gitattributes"), "*.py filter=x\n")
        patch = store.diff(work, self.path("private.git"), self.base, ENV)
        self.assertIn(b"-one\n+two\n", patch)
        self.assertIn(b"+++ b/pkg/new.py\n", patch)
        self.assertFalse(os.path.exists(ran))


class ClaimTest(TempTest):
    def test_claim_is_exclusive(self):
        runs = self.path("runs")
        self.assertEqual(os.path.join(runs, "A1-full-1"), store.claim(runs, "A1-full-1"))
        self.assertEqual([], os.listdir(os.path.join(runs, "A1-full-1")))
        with self.assertRaises(FileExistsError):
            store.claim(runs, "A1-full-1")
        store.claim(runs, "A1-full-10")

    def test_claim_refuses_a_job_with_leftover_results(self):
        # A paid run that failed or stopped must not be paid again by a rerun.
        for number, leftover in enumerate((".A1-full-1.partial", "A1-full-1.failed-1")):
            runs = self.path("runs%d" % number)
            os.makedirs(os.path.join(runs, leftover))
            with self.assertRaises(FileExistsError, msg=leftover):
                store.claim(runs, "A1-full-1")
            self.assertEqual([leftover], os.listdir(runs))


class KeepTest(TempTest):
    NAMES = ["diff.patch", "exit_code", "stderr.log", "stream.jsonl"]

    def paid_run(self, label):
        """A claimed job and the scratch folder that a model call left behind."""
        runs, scratch = self.path(label, "runs"), self.path(label, "scratch")
        for name in ("exit_code", "stderr.log", "stream.jsonl"):
            write(os.path.join(scratch, "out", name), name)
        store.claim(runs, "job")

        def collect():
            write(os.path.join(scratch, "out", "diff.patch"), "diff.patch")
        return runs, scratch, collect

    def listing(self, *parts):
        return sorted(os.listdir(os.path.join(*parts)))

    def test_results_saved(self):
        runs, scratch, collect = self.paid_run("ok")
        store.keep(runs, "job", scratch, collect)
        self.assertEqual(["job"], self.listing(runs))
        self.assertEqual(self.NAMES, self.listing(runs, "job"))
        self.assertFalse(os.path.exists(scratch))

    def test_final_is_all_or_nothing(self):
        for fail_after in range(1, len(self.NAMES) + 1):
            runs, scratch, collect = self.paid_run(str(fail_after))
            written = []

            def copy(source, target):
                shutil.copyfile(source, target)
                written.append(target)
                if len(written) == fail_after:
                    raise OSError("injected")

            with self.assertRaisesRegex(OSError, "injected"):
                store.keep(runs, "job", scratch, collect, copy)
            self.assertEqual([], self.listing(runs, "job"), fail_after)
            self.assertEqual(self.NAMES, self.listing(runs, "job.failed-1"), fail_after)

    def test_results_become_final_by_one_rename(self):
        runs, scratch, collect = self.paid_run("last")
        with mock.patch.object(os, "rename", side_effect=OSError("injected")), \
                self.assertRaisesRegex(OSError, "injected"):
            store.keep(runs, "job", scratch, collect)
        self.assertEqual([], self.listing(runs, "job"))  # the last step failed, so no part is final

        runs, scratch, collect = self.paid_run("moved")
        written = {}

        def copy(source, target):
            shutil.copyfile(source, target)
            written[os.path.basename(target)] = os.stat(target).st_ino

        real, seen = os.rename, []

        def rename(source, target):
            real(source, target)
            seen.append(self.listing(runs, "job"))

        with mock.patch.object(os, "rename", rename):
            store.keep(runs, "job", scratch, collect, copy)
        self.assertEqual([self.NAMES], seen)  # one rename, and all the files appear with it
        # The final files are the ones that were written: a second copy would make new ones.
        self.assertEqual(written, {name: os.stat(os.path.join(runs, "job", name)).st_ino for name in self.NAMES})

    def test_keep_paid_output_on_post_failure(self):
        runs, scratch, _ = self.paid_run("post")

        def collect():
            raise RuntimeError("injected")

        with self.assertRaisesRegex(RuntimeError, "injected"):
            store.keep(runs, "job", scratch, collect)
        self.assertEqual([], self.listing(runs, "job"))
        for name in ("exit_code", "stderr.log", "stream.jsonl"):
            self.assertEqual(name, read(os.path.join(runs, "job.failed-1", name)))
        self.assertFalse(os.path.exists(scratch))

    def test_scratch_removed_last(self):
        runs, scratch, collect = self.paid_run("full")

        def copy(source, target):
            raise OSError("disk full")

        with self.assertRaisesRegex(OSError, "disk full"):
            store.keep(runs, "job", scratch, collect, copy)
        self.assertEqual(self.NAMES, self.listing(scratch, "out"))
