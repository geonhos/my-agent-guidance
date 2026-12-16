---
name: git-workflow
description: "Git and GitHub workflow: issues, branch names, commit messages, pull requests and labels. Load before creating an issue, a branch, a commit, a pull request or a comment, before labelling or closing an issue, and before merging."
---

# Git and GitHub workflow

Use this before you create an issue, a branch, a commit, a pull request or a comment.
Use it also before you label or close an issue, and before you merge.
This is the full rule set. The plugin's SessionStart hook carries the short form.
Sources: Conventional Commits 1.0.0, Chris Beams, "How to Write a Git Commit Message", and GitHub Docs, "Linking a pull request to an issue".

## Precedence
- If the repository's own instructions (AGENTS.md, CONTRIBUTING.md, a pull request template) or your agent role's instructions set a different convention, follow those instructions.
- This guide fills the gaps that the repository and your agent role leave open.

## Language of git artifacts
- Commit messages, branch names and pull request titles are English.
- Issue and pull request bodies are for people. Write them in the language that the repository's writing guidance sets, else in the requester's language.
- Fixed tokens stay as they are in any language.
- Fixed tokens are the headings `## Summary` and `## Test plan`, keyword lines such as `Fixes #N` and `Refs #N`, label names, and code.

## Secrets
- Redact a log or command output before you put it into an issue, a pull request, a comment or a commit message. Replace the value of every secret (key, token, password) with `<redacted>`.
- Quote a secret by its name, never by its value: "`DATABASE_URL` is empty".
- If a secret value is already published, tell the user at once. Editing the text does not undo it: the secret must be revoked and issued again.

## Issues
- Every change someone asks for has an issue before the work starts. If an issue for it exists, link that one.
- An agent that reports its results to another session does not create an issue. It writes the item that needs one in its report. It creates the issue when its role's instructions or the request say so.
- Decide the kind when you create the issue. A task that someone asked for has no kind label. An item you find while working gets `follow-up`.
- Do not add kind labels such as `bug` or `enhancement` to a task.
- Title: one sentence that states the goal or the problem, in the issue's language, with no type prefix.
- Task body headings, written in the issue's language: `## Background` (why), `## Task` (what), `## Constraints`, `## Done criteria`. In a Korean issue they are 배경, 할 일, 제약, 완료 기준.
- Follow-up body: what you found, where (`file:line`), in which pull request or review, and why the current pull request did not absorb it.
- A `needs-user` body says what the person must do or decide, and the date or event it waits for.
- Put a plan, and the answers to its questions, on the issue as the body or a comment. Do not put them in repository files.
- File a follow-up issue at once, not at the end of the work. This covers flaky-test records, bugs outside the current change, reminders, review items that the current pull request does not fix, and items that wait for a person.
- A flaky-test record has `flake` in its title. A recurrence is a comment on that issue, not a new issue.
- Ask a decision that blocks the work now. Do not file it as an issue.
- Close a `follow-up` issue that has had no comment or pull request for 14 days as not planned, with a one-line reason. Never close one that carries `needs-user` this way.

## Branches
- Name: `<type>/<issue#>-<slug>`. The type is `feat`, `fix` or `docs`.
- Slug: the issue title in lowercase ASCII, with every other character replaced by `-`, cut to at most 30 characters. Use `task` when nothing is left, for example for a Korean title.
- Branch from the up-to-date default branch (`origin/HEAD`). Use one branch per issue.
- Push with an explicit target: `git push -u origin <branch>`. Then check that `git ls-remote origin <branch>` shows your `HEAD` commit: exit code 0 alone does not prove that the branch was pushed.
- After the merge, delete the branch, locally and on the remote.

## Commits
- Format: Conventional Commits, `<type>(<scope>)?: <subject>`.
- Types: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `perf`. Put `!` after the type for a breaking change.
- Subject: imperative mood, lowercase after the colon, no final period, at most 72 characters.
- Body (optional): explain why, not how. Wrap lines at 72 characters.
- Stage named files, not everything (`git add -A`).
- Never rewrite published history. Never discard changes you did not make.
- Do not use `git stash` where several worktrees share one repository.

## Pull requests
- Title: the Conventional Commit subject of the change. The squash commit takes it, and GitHub appends `(#N)`.
- Body:

  ```text
  ## Summary
  <what changed and why; the issue it serves; what is left out and why>

  ## Test plan
  - <command → result>; new tests fail on the old code; review result

  Fixes #N
  ```

- Write `Fixes #N` when the merge completes the issue. Write `Refs #N` when it does not, for example a stage of staged work or a partial fix.
- Closing keywords work only in a pull request into the default branch. Use the forms GitHub lists: close, closes, closed, fix, fixes, fixed, resolve, resolves, resolved.
- State known limitations and false positives in the Summary.
- Merge with a squash merge, and only when a person says so in the current conversation.
- Never bypass branch protections (`--admin`). Never merge with a failing or pending check.

## Labels
| label | meaning | apply when | remove when |
|-------|---------|------------|-------------|
| `needs-user` | A person must read or act on this issue. | A bug blocks work, a person must act (a machine setting, deleting something on GitHub), or a decision waits for a date or event. | The person has answered or acted. |
| `follow-up` | Found while working on another change, left for a later change. | You file an item as described under Issues. | A pull request closes it, or it is closed after 14 quiet days. |

- An item found while working that needs a person carries both labels.
- Open tasks: `gh issue list --search "-label:follow-up"`.
- Issues a person must handle: `gh issue list --label needs-user`.

## Setup
Create the labels once per repository.

```bash
gh label create needs-user --color D93F0B --description "A person must read or act on this issue"
gh label create follow-up  --color D93F0B --description "Found while working on another change, left for a later change"
```

The commands omit `--force`. An existing label keeps its colour and description, so a repository set up by another tool stays unchanged.

## Review criteria
Report an item when the change has one of these:
- A commit subject or pull request title that is not in `type(scope): subject` form.
- A pull request body without `## Summary`, `## Test plan` or a `Fixes` or `Refs` line.
- `Fixes` on a pull request that leaves part of the issue open.
- A branch name that does not match `<type>/<issue#>-<slug>` with type `feat`, `fix` or `docs`.
- A commit message, or a line the change adds, that holds the value of a secret (key, token, password).
