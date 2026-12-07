---
name: document-structure
description: "Document structure guide: which document kind to write and its sections. Load before creating or restructuring a README, a decision record, a research or probe note, a troubleshooting page, a how-to or a plan; not for sentence style."
---

# Document structure guide

Use this before you create or restructure a document. It covers structure only: which kinds exist, their
sections and order, frontmatter, size, where a document lives and how it ends. Sentence style and paragraph
style belong to the language guides enabled for the repository. This guide does not restate them.

Two public sources shape the decision record and the how-to: Michael Nygard, "Documenting Architecture
Decisions", and the Diátaxis framework.

## Which kind to write

| You want to record | Kind | Where it lives |
|--------------------|------|----------------|
| What a repository or plugin is and how to use it | README | `README.md` |
| A decision and why it was taken | Decision record | a numbered file `NNNN-<slug>.md` |
| The result of a measurement or a check | Research / probe note | a dated file `YYYY-MM-DD-<slug>.md` |
| A trap that cost time and how to avoid it | Troubleshooting page | one page per trap |
| A procedure someone repeats | How-to | one page per task |
| Findings and a proposed course of action | Plan | the issue body or a comment |
| Per-command or per-key facts | Reference document | organised per command or key |

A reference document and an architecture document have no skeleton here. Apply the all-documents rules and the
reference rule below.

## Rules for all documents

- Record what the code cannot show: traps, reasons, decisions and measurements.
- Do not document what the code or git history already shows, such as structure, signatures and past changes.
- Keep one canonical place per fact. Other documents link to it.
- Do not state the size of a collection that changes ("27 pages", "13 links") unless the document is dated.
- Cite the source of every claim about behaviour: `file:line`, a commit, an issue, or the command that showed it.
- Title a document with its subject or its result. Never use "Notes" or "Misc".

## README

Skeleton. Sections marked optional can be left out.

```markdown
# <name>

<one paragraph: what it is, who uses it, what it does not do>

## Install            (prerequisites, one command block)
## Use / Enable       (minimal working example)
## Update             (optional)
## Uninstall          (optional)
## How it works / Workflow   (optional, short)
## Commands / Contents       (table)
## Stable names       (optional: names other repositories depend on; do not rename)
## Where things are   (links to reference, decisions, research)
## Tests / Verification
```

- Keep install, setup, workflow and commands in the README. Move edge cases and full option lists to a reference document.
- Say in the first paragraph what the project is and what it is not.
- State an unverified behaviour as unverified, and link to the note that records the check.
- List the names other repositories reference in a "do not rename" table.

## Reference document

- Organise it per command or config key.
- Give each structured output a table.
- Make every row hold for every value of the enum in its field.

## Decision record

Number the files `NNNN-<slug>.md` and keep them for good. A superseded record gets a banner, not a deletion.

```markdown
---
type: decision
status: active | superseded
updated: YYYY-MM-DD
sources: [issue, comment URL, commit, file:line]
---
# NNNN: <the decision as a sentence>

> (only when superseded) Superseded by [NNNN](...): <what part>.

**Context.** <the problem, with numbers>

**Decision.** <numbered or bulleted rules; each line cites its source>

**Status.** <active / superseded; what it narrows>

**Consequences.** <what changes, what it costs, how to undo>

**Rejected options.** <option: why not>
```

- Cite the source (an issue number or a comment URL) on every new line of the decision.
- Write a decision made in conversation first as an issue comment, then cite that comment.
- When a decision narrows an older one, update every clause of the older one that it narrows.

## Research or probe note

Name a dated note `YYYY-MM-DD-<slug>.md`.

```markdown
# <question or claim under test>

**Result:** <one or two sentences: the answer and the decision taken>

Date, tool versions, run count (and its cap), cost.

## Setup        (commands, inputs, conditions)
## Results      (table: check | result)
## Runs         (numbered, one line each)
## Limits       (sample size, what was not tested)
## Reproduce    (optional: commands)
```

- Put the result first.
- State the run count, its cap and the side effects of running the check.
- Keep raw data out of the main branch. The note keeps the summary and links a permalink to the data.

## Troubleshooting page

```markdown
# <the trap in a few words>

**Symptom.**
**Cause.**
**Fix.**
**Evidence.**
```

- Write one trap per page.
- Delete the page when the code that caused the trap is gone. Record the deletion where the repository records such changes: a log page or the commit message.

## How-to

```markdown
# <task>: <one-line rule>

<context paragraph>

## Rules             (who decides what)
## Who runs what     (optional)
## Steps             (numbered; each step a command)
## Check             (or a final numbered step)
```

- Write each step as one command or one action someone can run.
- End with a check that shows the task worked.

## Plan or design proposal

A plan lives on the issue, as the body or as a comment. It is not a file in the repository. Record the answers to its questions on the same issue, in one comment.

```markdown
## <findings and plan>
### What exists now      (with file:line)
### Options              (table: option | content | pros | cons; recommended marked)
### Steps                (numbered, each a PR or a stage)
### Risks
### Decisions needed     (question + recommended answer)
```

## Wiki

Apply this section only if the repository keeps a wiki.

- Give each page the frontmatter keys `type`, `status` (`draft`, `active`, `stale` or `superseded`), `updated`, `sources` and `verified_by`.
- Keep one index line per page: `- [title](path): hook (status, updated)`.
- Keep the index to 80 lines or fewer and each page to 150 lines or fewer.

## Review criteria

Report an item when a document that the change adds or restructures:

- lacks a section its kind requires, or orders the sections differently;
- is a decision record without `sources`, or a superseded one without a banner;
- puts anything but the result first in a research note;
- states the size of a collection in an undated document.

These are Minor findings, not style items.
