---
name: prose-check
description: Review docs, guides, PRs, UI copy, diagram labels and other reader-facing prose. Use while drafting or when asked to proofread, simplify, check STE compliance, or fix awkward Korean or translationese. Review Korean paragraphs for usefulness, grammar, register and flow, then check technical terminology and wording. Apply ASD-STE100 to English and stricter action and warning rules to procedures. Report located findings with rewrites. Skip casual chat.
---

## When writing

Start with the reader’s purpose and the facts they need. A short change report can be a paragraph. Give headings to sections readers need to find independently. In Korean, keep the topic recognizable across sentences and choose verbs that fit their subjects and objects. Preserve an author’s wording when it already does that job.

Use the project's product terms and voice. For procedures, give one action per step and put its conditions first. Place a warning before the hazardous action and state the consequence. For English, follow STE as written (25 words for descriptions and 20 for instructions). For Korean, sentence length prompts a closer read. The rule tags and their scope are in `references/rules.md`.

Before publishing a draft, review it with Steps 0–3.

## Inputs

- **Files**: review each path given, whole file.
- **Changed lines only**: review only what a change added or modified.
  - `--diff`: uncommitted changes (`git diff HEAD`) and new untracked files.
  - `--staged`: staged changes (`git diff --cached`).
  - `--base=<ref>`: changes on this branch since it left `<ref>` (`git diff <ref>...HEAD`).
- **`--pr <number>`**: review the title and body from `gh pr view <number> --json title,body`. To review the PR's file changes too, check out its branch and use `--base=<its base branch>`.
- **Pasted text** or "the text above": write it to a file in the scratchpad and review that file, so line numbers work.
- **Text extracted from a structured document** (report fields, JSON values): keep the structure. Write prose as paragraphs, steps as list items, and labels as table rows. The speech-level rule (K9) counts paragraphs, lists, and tables separately. A file that turns every field into a paragraph reports each list item as a speech-level mix.
- **Nothing given**: use `--base=<default branch>` and say which base you chose.

In the changed-lines modes, the script reads each whole file for sentence context but reports only candidates on added or modified lines. It looks at Markdown, text, HTML, SVG, and JSON files. Code files are left out because comments are compressed on purpose (Step 0). Add `--code` to include JS and TS files.

Options:

- `--procedure`: the text is a procedure. Use 12 어절 / 20 words instead of 15 / 25.
- `--all`: show every S2 candidate, not only rules that occur three or more times in a file.
- `--strict`: English only. Also apply the STE dictionary rules (1.1–1.4, 9.2). This skill does not bundle the dictionary, so say that word-level compliance needs the official dictionary or a deterministic checker such as OneRead.
- `--fix`: apply the findings after reporting them. See "Fixing".

## Step 0 — Classify and read the paragraph

For each text, decide three things before reading for problems:

1. **Language.** Korean, English, or mixed. In mixed text, apply the Korean column to Korean sentences and STE as written to English sentences.
2. **Type.** Procedure, warning, description, or label (table cell, heading, diagram text, UI string). Strictness by type is in `references/rules.md` §5.
3. **Target.** Review text that people who do not know the code will read. Code comments, ADRs, and design notes are compressed on purpose. Review them only when the user asks or the project's rules say so (`references/korean-patterns.md` §4).

A project's own writing rules take precedence over this skill. Look for them in `CLAUDE.md`, `AGENTS.md`, or a style guide before you start.

Before viewing the script output, read each heading with the paragraph below it and the sentences on either side of a change. What does the reader learn here or need to do next? Try removing a heading, an opening promise or a closing recap. If the same facts, decision and navigation survive, propose the deletion (K11). Keep an independently useful summary, a required template field, a warning or an exception.

Read each surviving Korean paragraph once for meaning. Note where you had to reread to find the subject, attach a modifier or work out a change of actor. For an isolated sentence, judge only what the available context supports. Independent snippets in a collection are not consecutive events. Carry these notes into Step 2 even if the machine reports nothing.

## Step 1 — Machine candidates

Run the script from the repository you review. `<skill-dir>` is the directory that holds this SKILL.md.

```bash
node <skill-dir>/scripts/check.mjs [--procedure] <file...>        # whole files
node <skill-dir>/scripts/check.mjs --base=main [--procedure] [path...]   # changed lines only
```

Exit code 0 means no candidates, 1 means candidates, and 2 means a file or git error.

The script reads raw text, including SVG `<text>`, table headers, and `title`/`alt` attributes.

Each candidate carries a group letter and, where one exists, the STE rule number or Korean-only rule:

| Group | Checks |
|---|---|
| A–E | Invented metaphors (K3), code-comment idiom (1.10), calques (K2, K6), vague verbs (3.7), sentence rules |
| F | Speech level (K9): body sentences that differ from the document's main level. Markdown, text, and HTML files |
| G | Spoken forms (K10): contractions, spoken endings, discourse markers, spoken adverbs |
| H | Discourse frames (K11): empty contrasts, colon lead-ins, self-answered questions, summary signposts, chat phrases |
| I | Formatting (K12): whole-sentence bold, em dashes in prose |

Each candidate also has a severity. S1 candidates are always listed. S2 candidates are common in human writing too. The script lists them only when the same rule occurs three or more times in a file. Below that, it prints one summary line. `rules.md` §3 explains the severities.

The script also reports two kinds of whole-file candidates. One is two words for the same action, such as `재다` and `측정` (1.11). The other is one light verb used in several sentence patterns, such as `보다` (1.3).

If a quarter or more of the body sentences use another speech level, the script prints one `주의` line for the file. The usual cause is a flattened extract: lists or tables written as paragraphs. Fix the extract first, then read the K9 candidates again.

Korean morphology comes from Kiwi (kiwipiepy, model `cong-global`), for Markdown, text, and HTML files. With Kiwi, the script finds contractions such as `~는 건`, spoken adverbs, and interjections by part of speech. It also classifies sentence endings that the surface form cannot, such as noun-form endings (`높아짐`). Without Kiwi, the script uses regex only and misses some of these. If the Kiwi helper fails or runs longer than 5 minutes (`PROSE_CHECK_KIWI_TIMEOUT_MS`), the script says so and continues with regex only.

If the output starts with `[형태소 분석기 없음]`, ask the user once whether to install Kiwi. The setup installs kiwipiepy into `~/.cache/prose-check` (about 140 MB).

- If the user agrees, run the setup and then run the check again.
- If the user declines, run `--skip-setup`. Later runs use regex and do not show the prompt again.
- If you cannot ask, for example when another skill runs this review on its own, continue with regex and say so in the report.

```bash
node <skill-dir>/scripts/check.mjs --setup        # install Kiwi
node <skill-dir>/scripts/check.mjs --skip-setup   # do not install, do not ask again
```

The script skips text that a reader does not see: `<script>`, `<style>`, HTML comments, `<pre>`, fenced code blocks, and code spans (backticks or `<code>`). A code span counts as one 어절 and never gives a word candidate. Block tags such as `</p>`, `</li>`, `</td>`, and `<br>` end a sentence, so text from neighbouring elements does not join into one long sentence. A noun chain that repeats in a table is reported once, with a count. Text in quotes, quote lines (`>`), and HTML `<blockquote>` or `<q>` gives no word candidate either, because it is someone else's words or a mention of a pattern. For the speech level, each HTML block element is one paragraph. Headings, table cells, captions, buttons, and fragments without end punctuation (card titles, link text) are labels and do not count.

Zero candidates is not a pass. The word lists record past mistakes, and the next mistake uses a word that is not on the list. Always do Step 2.

### Allow list

A project can declare phrases that state a fact in its own domain, such as `메시지가 남아 있` for an SQS queue that still holds messages. Put them in `.prose-check-allow` at the repository root, one phrase per line. Text after `#` is a comment. The script does not report a word candidate that lies inside such a phrase, and it prints how many candidates it left out.

- A phrase must have two or more 어절. A single word such as `남아` is ignored with a warning, so the list cannot hide a word everywhere.
- The script matches the phrase against the raw file text. Write it as it appears in the file.
- Record a phrase only after the contextual check in `references/korean-patterns.md` §6. The list records a judgment. It is not a rule, and Step 2 still reads those sentences.
- The script looks for the file from the reviewed file's directory up to the repository root (the first directory with `.git`).
- A reviewed file outside any repository, such as text extracted to a temporary folder, uses the list of the current directory's repository. A file inside another repository does not borrow it.

The tests for this script are in the source repository, not in the installed skill. See "Maintaining the lists".

## Step 2 — Read against the rules

Read sentence by sentence with `references/rules.md` open. For Korean, also use `references/korean-patterns.md`.

In the changed-lines modes, report findings on changed lines. Read the lines around them for context. Report an unchanged line only when the change breaks it. For example, a changed line renames a term that an unchanged line still uses (1.11).

1. **Grammar (K13).** Match case particles to the predicate, including words shared across a list or coordinated clauses. Check whether the subject can do what the verb says and whether the object normally goes with that verb in this domain. Spell out the changed meaning or the missing link.
2. **Flow (K14).** Identify what the sentence describes and what it says about that subject. If the reader must get through a long qualifier to discover the subject, try moving it ahead of the qualifier before changing any words. Keep a clear omitted subject. Restore the name where the actor changes or a pronoun has two possible referents. Join clauses when that clarifies a cause, condition or contrast. Check what each modifier or comparison refers to after the edit.
3. **Technical wording.** Read the phrases inside each sentence as well. If consecutive nouns hide a modifier or a link between two actions, restore the particle or verb (STE 2.1, 4.2). If a passive hides who must act, identify the actor (3.6). If a noun carries the action or the predicate repeats it, try the verb (3.7, 3.4). Keep an automatic action, result state or change in capability explicit. Use K13 for a mismatch in grammar or word choice and K14 for the order or connection of information. Use the more specific STE tag when it describes the issue.
   Check the source and screen for doubtful terms (K1–K3, K6, STE 1.10). Keep established names stable (1.11). A familiar verb can have different senses when its complements make the action clear (1.3).
4. **Register and form.** Match the relationship between writer and reader and the voice of adjacent prose (K9, K10). Preserve an idiomatic contraction, passive or repeated term if it fits. Use a list, table or heading when it helps the reader find, compare or perform something (4.3, 9.4). Diagram labels must identify actors, objects and actions (K5). Report formatting only when it interferes with meaning or navigation (K12).
5. **Procedures and warnings.** Verify each prerequisite before its instruction, one action per step, and the warning before the hazardous step. Keep commands out of notes (5.2–5.5, 7.1–7.3). Recheck English against its STE rules.

## Step 3 — Sweep and family search

When you decide a word must change, search the whole file for it, including SVG text, table headers, attributes, legends, and captions. Then find other words that came from the same source, such as the same code comment or ADR. They usually carry the same problem. Also search for other words that name the same action, because the text may already use two (`references/korean-patterns.md` §8).

## Report

Give the smallest set of findings that would change the reader’s understanding or remove needless work. In file order, give the location, the closest rule tag, why this passage causes trouble and a concrete rewrite, deletion or move. For a grammatical error, identify the words that fail to agree. For a style suggestion, show what the reader could misread, unnecessarily repeat or struggle to find. One finding is enough for a passage and its redundant heading.

```
docs/guide.md:42  [K14 한국어 고유]  ‘이 파일’이 원본과 복사본 중 어느 쪽인지 알 수 없다.
  → ‘복사본을 첨부하세요.’
```

If there are no findings, say so briefly. Include candidate-by-candidate reasoning or counts when the caller requests an audit or a measurement. Use the requested report schema for automated evaluations.

## Fixing

Edit only when the user asked for fixes, passed `--fix`, or the invoking skill says to apply them.

- Rewrite whole sentences, particles included (STE 9.1). Never bulk-replace a word (K7).
- For a comment edit, verify that the generated output stays the same. When the request covers UI copy in code, edit the displayed text and check the rendered result or its tests. Preserve interpolation, message keys and values the program uses for control flow.
- After editing, check the diff for broken particles, doubled words, and edits inside longer words (`references/korean-patterns.md` §7). Then run Step 1 again.

## Maintaining the lists

The word lists record past mistakes, and models change their habits between versions. Re-measure them instead of only adding words by hand. `references/korean-patterns.md` §10 has the procedure.

The maintenance tools and their data are not part of the installed skill, so an install does not copy them. They are in the source repository (`cranemont/agent-plugins`), in `scripts/prose-check/`. Run them from the repository root.

- `excess.mjs`: compares AI output (Claude Code transcripts by default, or given files) with the morpheme frequencies of human Korean technical writing published before 2022-11-30. It lists morphemes with a high frequency ratio and G². Transcript text is shown only on screen and never saved.
- `baseline.mjs`: rebuilds the frequency tables, counts only. The core table `baseline.tsv` is committed and holds what the default run reads. The full table, with nouns and morpheme pairs, goes to the data folder.
- `check.mjs --tsv=<file>` and `precision.mjs`: label candidates `y`/`n`, then measure precision per rule. Demote or remove a rule with more than 10% false positives.
- `test.mjs` and `check.test.mjs`: rule fixtures in both Kiwi and regex modes, and script behaviour. Run them after every rule change.
- `pairs.mjs`: the verification loop. It runs the check on sentence pairs that the National Institute of Korean Language edited (`pairs/style.tsv`). It reports how many original sentences get a candidate for the expected rule, and which candidates remain on the edited sentences. Then it compares the result with the saved reference (`pairs/results.json`). It fails when a rule change misses a pair that it found before, or adds a candidate to an edited sentence. `--human` also measures candidates per 1,000 어절 in the human baseline. Run it with `test.mjs` after every rule change. Save a new reference with `--save` when the result improves and the precision of the new candidates is checked.
- `judge.mjs` and the repository skill `.claude/skills/prose-check-eval`: measure the whole skill, script and model together, on the same pairs. The skill runs one subagent per file. Each subagent reviews a file that mixes original and edited sentences, without the answers. `judge.mjs` scores the reports against the edits and against the script alone. Model results vary between runs, so this is a measurement, not a regression gate.
- `vocab.mjs`: measures whether the institute's basic vocabulary grades separate hard words (STE 1.9). The result is in `references/research.md` §9. It is not a rule.
- `calibrate.mjs`: re-measures the 12 / 15 어절 guide (`references/calibration.md`).

## Rules

- The project's own writing rules win over this skill.
- Every finding cites a tag from `references/rules.md`. Do not invent rules.
- Length alone does not justify a rewrite.
- Respond in the user's language.

## References

- `references/rules.md`: the 53 STE rules, each with its Korean application and tag. It also holds the Korean-only rules K1–K14, the definition of plain written Korean, and severities. It also holds the length guides, strictness by text type, rejected alternatives, examples, and pass criteria.
- `references/korean-patterns.md`: the four questions, three causes, calque and vague-verb tables, false positives, how to fix without breaking particles.
- `references/calibration.md`: the measurement behind 12 / 15 어절 (ratio 0.62 on 43 official STE examples), its limits, and how to redo it in the source repository.
- `references/research.md`: where each rule came from, STE sources, effect studies, critiques, LLM and STE. §8 holds the evidence for K9–K12. §9 compares this skill with existing Korean checkers and research, and records the detection rate on edited sentence pairs.
