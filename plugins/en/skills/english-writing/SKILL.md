---
name: english-writing
description: English writing guide for machine-facing and English text. Load before writing an agent prompt, a task brief, a report, a wiki page or an English document, or before reviewing English text; not needed for Korean text.
---

# English writing guide

Use this before you write an agent prompt, a task brief, a report, a wiki page or an English document.
Use it also when you review English text.
This is the full rule set. The plugin's SessionStart hook carries the short form that applies to every session.
Commit and PR-title format is outside this guide.
Sources: ASD-STE100, Google developer documentation style guide, Microsoft Writing Style Guide, plainlanguage.gov, Anthropic prompt engineering docs ("Be clear and direct").
If the repository's own instructions (AGENTS.md, CONTRIBUTING.md) or your agent role's instructions set a different rule, follow those instructions.

## Where English is used
- Machine-facing text is English: code, code comments, commit messages, PR titles, agent prompts, task briefs, reports and wiki pages.
- Text for people (chat, issues, PR bodies, README) follows the writing guidance enabled for the repository. Without such guidance, use the reader's language.
- Keep code, commands, paths, identifiers and quoted output exactly as they are.

## Sentences
- One point per sentence. Use at most 25 words. A sentence that is long only because of a path, a command or a code span may stay.
- Procedure steps have at most 20 words.
- Lead with the conclusion. The first sentence of a paragraph or report states the result.
- Use the active voice and name who or what acts. Use the passive only when the actor is unknown or does not matter.
- Never put in an actor the source does not name. "The lint rule misses it" does not become "Git misses it".
- Use the present tense for what is true now. Do not describe a planned state as current.
- Write instructions in the imperative ("Run the suite"). Put the condition first ("If X, do Y").
- State what is certain plainly. Hedge only real uncertainty, and say what is unknown.

## Keeping facts when rewriting
- When you shorten, split or rewrite, keep every fact, number, condition, qualifier and citation. Add no inference. "Would have caught" stays conditional.
- A shared qualifier must not spread when you compress a list into one line. Put a citation on the sentence whose source it is.
- Before you write a statement about what code or a past decision does, check it against that code or record. Do this wherever the wording came from (plan, audit, brief).

## Words
- Use a number, a name, a version or `file:line` instead of "many", "soon", "recently", "various" or "latest".
- Do not end a list with "etc." or "and so on". Name every item or link the full list.
- Use one term per thing. Do not alternate synonyms for variety.
- Use plain words: "use" not "utilize" or "leverage", "about" not "approximately", "so" not "therefore" where it reads naturally.

## Prompts and task briefs
These are texts an agent acts on.
- State the goal, the area (files), the constraints and the done criteria. The reader then needs nothing else.
- Say what to do. When you forbid something, say what to do instead and why.
- Write one rule per bullet. Name the condition and the exceptions in the rule itself, not in a later paragraph.
- Keep one canonical copy of a rule and point to it. Do not restate it in several prompts.

## Reports
These are texts that hand work back.
- The first line is the status or the answer. Then list findings as one-line bullets with evidence (`file:line`, or command → result). Then give what was not verified and the open questions.
- Say what you did not check and which tool calls failed. Do not omit them.

## Do not write
No filler or stock phrases: "Great question", "Let's dive in", "It's worth noting", "In summary", "seamless", "robust", "leverage", "delve".
No metaphors, no emoji decoration and no closing pleasantries.

## Checklist
- Count the words of each sentence you wrote or changed. Split every one over 25 words. A path, command or code span may be the exception.
- Does each paragraph start with its conclusion?
- Is every fact, number, condition and actor of the source unchanged?
- Is each thing named by one term?
- Is there a needless passive?

## Review criteria for Style
A checklist for reviewing English text. Check only the English lines that the change adds or edits; leave unchanged lines alone.
Collect what you find in one list and use the report shape the review asks for. This section defines only what counts as an item.

Report an item when an English line that the change adds or edits has one of these three:
- A sentence over 25 words. Count each sentence from its start to the ending `.`, `?` or `!`. Skip one that is long only because of a path, a command or a code span.
- A phrase from the "Do not write" list.
- A vague quantity or a closing "etc." where a number or a list was available: "many", "several", "soon", "recently", "various", "etc.".

For each item give `file:line`, a short quote and what is wrong, with a rewrite when it is short. A rewrite keeps every fact, number and condition.
The passive voice is not an item: it gives too many false positives.
Out of scope for Style: code identifiers, quoted output and commit-message format.
