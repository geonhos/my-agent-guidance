"""The work copy, its diff, and the folders that hold the results."""

import glob
import os
import shutil
import subprocess

# Set in the work copy itself, so they hold for the agent's git too.
WORK_CONFIG = (("user.name", "dev"), ("user.email", "dev@example.com"), ("commit.gpgsign", "false"),
               ("core.hooksPath", "/dev/null"), ("core.excludesFile", "/dev/null"))


def _run(argv, env, cwd):
    # In its own session: a signal to the group of the runner (Ctrl-C) must not end git half way.
    done = subprocess.run(argv, env=env, cwd=cwd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          start_new_session=True)
    return done.stdout


def _git(work, git_dir, env, *args):
    return _run(["git", "--git-dir=" + git_dir, "--work-tree=" + work] + list(args), env, work)


def prepare_work_copy(source, work, git_dir, env):
    """Make the repository the agent works in, keep a copy of its .git in git_dir, return the commit."""
    shutil.copytree(source, work, symlinks=True, ignore=shutil.ignore_patterns("__pycache__"))
    _run(["git", "init", "-q", "--template=", work], env, work)
    own = os.path.join(work, ".git")
    for key, value in WORK_CONFIG:
        _git(work, own, env, "config", key, value)
    _git(work, own, env, "add", "-A")
    _git(work, own, env, "commit", "-q", "-m", "initial commit")
    shutil.copytree(own, git_dir)
    return _git(work, own, env, "rev-parse", "HEAD").decode().strip()


def diff(work, git_dir, base, env):
    """The patch from base to the files in work. git_dir is the copy the agent did not edit."""
    # The agent can edit work/.git/config, and that config can name programs that git starts.
    _git(work, git_dir, env, "add", "-A")
    return _git(work, git_dir, env, "diff", "--cached", "--binary", "--no-ext-diff", "--no-textconv",
                "--no-color", "--src-prefix=a/", "--dst-prefix=b/", base)


def claim(runs, name):
    """Take the results folder of a job. Refuse a job that has results or the rest of a paid run."""
    os.makedirs(runs, exist_ok=True)
    final = os.path.join(runs, name)
    partial = os.path.join(runs, "." + name + ".partial")
    leftovers = [partial] if os.path.lexists(partial) else []
    leftovers += glob.glob(glob.escape(final) + ".failed-*")
    if leftovers:
        raise FileExistsError("an earlier run left %s: check it and move it away" % ", ".join(leftovers))
    os.mkdir(final)  # the exclusive step: fails when the folder exists in any shape
    return final


def _copy_all(source, folder, copy):
    for item in sorted(os.listdir(source)):
        copy(os.path.join(source, item), os.path.join(folder, item))


def keep(runs, name, scratch, collect, copy=shutil.copyfile):
    """Save the results of a paid call. collect() adds files to scratch/out first.

    The results become final by one rename onto the claim. On any error the files
    go to <name>.failed-1 instead. Scratch goes only after one set is saved.
    """
    out = os.path.join(scratch, "out")
    final = os.path.join(runs, name)
    try:
        collect()
        partial = os.path.join(runs, "." + name + ".partial")
        os.mkdir(partial)
        _copy_all(out, partial, copy)
        os.rename(partial, final)  # atomic; replaces the empty claim, fails when it is not empty
    except BaseException:
        os.mkdir(final + ".failed-1")
        _copy_all(out, final + ".failed-1", copy)
        shutil.rmtree(scratch)
        raise
    shutil.rmtree(scratch)
