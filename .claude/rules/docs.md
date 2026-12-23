---
paths:
  - "docs/**"
  - "README.md"
  - "CLAUDE.md"
  - ".claude/**/*.md"
  - "openspec/**"
---

# Docs and Claude config

- Roles: `roadmap.md` = status + Next up; `decisions.md` = settled/open design choices;
  `system-config.md` = planned settings/software; `research/` = verified findings;
  `openspec/specs/` = shipped, verified behavior; `openspec/changes/` = behavior changes in
  progress. Don't duplicate between them; link instead (decisions.md "OpenSpec").
- Specs: one durable capability per spec (kebab-case, flat layout). Each requirement states
  one behavior with SHALL/MUST, has `#### Scenario:` blocks with WHEN/THEN, and a
  "Verified by:" line naming the test or research note, or "not yet" and why. Keep that line
  to the test, date and note; run details (counts, versions, what was checked) go in the note.
  OpenSpec's `--strict` fails a requirement whose text (statement plus "Verified by:", up to
  the first scenario) is over 500 characters. Edit main specs
  directly only for a fix in wording or evidence; behavior changes go through a change's delta
  specs. Validate with `openspec validate --specs --strict` (and `--changes`).
- Decisions: heading, date `(YYYY-MM-DD)`, the choice, a one-line reason, alternatives
  considered. Reversals edit the entry and say what changed and when.
- Research notes: date tested, exact repro command (script in `tests/<topic>/`),
  results table, sources. Only what was verified; label anything inferred.
- Plain, short sentences. Absolute dates, never "yesterday" or "recently".
- CLAUDE.md is loaded every turn: keep it to essentials and pointers. Procedures go in
  skills (`.claude/skills/`), file-type conventions in rules (`.claude/rules/`).
- When a workflow changes, update the skill/rule/hook that encodes it in the same commit.
