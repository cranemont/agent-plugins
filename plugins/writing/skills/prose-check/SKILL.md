---
name: prose-check
description: Review existing prose when asked to proofread a document or PR, fix awkward wording, or audit ASD-STE100 compliance. Covers Korean and English, including UI copy, diagrams, and Git changes. Use plain-korean for ordinary Korean drafting and rewriting.
---

## Choose the text

Follow the project's writing conventions and the scope of the request. Review pasted text in place. When a caller supplies extracted text, preserve the distinction between paragraphs, lists and labels. For files, read each named file. For `--pr <number>`, read the title and body with `gh pr view <number> --json title,body`. To review the PR's files, use its checked-out head and base branch.

| Requested scope | Text to read |
|---|---|
| `--diff` | Working tree changes since HEAD, including untracked files |
| `--staged` | Index, using `git diff --cached` |
| `--base=<ref>` | Committed changes from the merge base through HEAD, using `git diff <ref>...HEAD` |

In a changed-lines review, read surrounding text from the same version. Report an unchanged line only when a change makes it incorrect. If the request gives no text or scope, use the repository's default branch as the base and name it.

## Review

Read headings with their paragraphs. Try removing an opening promise, redundant heading or closing recap. Keep any fact, condition, exception or navigation the reader would lose. Preserve required template fields and externally linked headings.

In Korean, read each verb with its subject and objects, including every item in a list. If a verb clashes with its object, try a verb that fits the stated object. Check what each modifier attaches to and when the reader learns what the sentence is about. If a comparison or omitted subject could point to two things, name the intended one when the context identifies it. [Korean examples](references/korean-patterns.md)

Preserve the register, actor, timing and degree of certainty. After shortening an instruction, check when the reader can act and what that action does. Keep automatic steps explicit. Check these details against the original when reviewing a translation. Keep familiar verbs when their objects make the sense clear. Check a suspected terminology mismatch against the screen or other source for that feature.

For English, use the STE rules. In procedures, check prerequisites, one action per step, and warnings before the hazardous action. In mixed documents, apply each language's conventions to its own passages. Consult the [rule table](references/rules.md) for STE audits, rule numbers or a disputed case. For `--strict` English audits, verify word-level compliance against the official STE dictionary or identify it as unverified.

### Check files and diffs

Run the checker from the repository under review. Use the directory containing this SKILL.md for `<skill-dir>`.

```sh
node <skill-dir>/scripts/check.mjs <file...>
node <skill-dir>/scripts/check.mjs --staged [path...]
```

Use the requested Git option from the table above. Add `--procedure` for instructions, `--all` to list every low-priority candidate, or `--code` to include JS/TS files in a diff. Exit codes are 0 when no candidate meets the reporting threshold, 1 for findings to review and 2 for an input error. Read the passage before accepting a candidate. A clean run still needs the paragraph review above.

Kiwi helps detect Korean speech levels and contractions. If it is unavailable, continue with the regex results. Install it with `--setup` when the user requests it. A project can record recurring false positives in [its allow list](references/korean-patterns.md#6-오탐-낱말-자체는-잘못이-없다).

## Report

In the user's language, give the location, the specific reading problem and a rewrite or deletion. For pasted text, a short quotation can identify the location. Report each issue once. If the passage is clear, say so briefly. Include rule tags for a requested STE audit or evaluation, following the caller's schema.

Apply edits when the user or calling workflow requests fixes, including `--fix`. Preserve identifiers, interpolation and UI labels outside the requested edits. If working text has moved on from the version reviewed, apply only fixes that still match. Read the resulting diff for changed meaning or broken particles before rerunning the file check.

[Rule sources](references/research.md) · [Sentence-length calibration](references/calibration.md) · [Maintainer tools and evaluations](https://github.com/cranemont/agent-plugins/tree/main/scripts/prose-check)
