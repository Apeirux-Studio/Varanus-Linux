---
name: handoff
description: End-of-session handoff for Varanus OS. Updates docs/roadmap.md (and decisions/research docs when needed) so the next session can resume with no context from this one, then commits, and pushes unless a roadmap hold keeps package changes off OBS. Use when the user runs /handoff or says they're wrapping up or ending the session.
model: sonnet
---

# Handoff

Goal: a fresh session that reads only `CLAUDE.md` and `docs/roadmap.md` can pick up
exactly where this one stopped. Be token-frugal. Don't reread docs you already
have in context, and use `--stat` instead of full diffs.

## Steps

1. **See what changed.** Run `git status --short` and `git diff --stat`, plus
   `git log --oneline origin/main..HEAD` for any unpushed commits. Unpushed commits may be
   held back on purpose (step 6): don't treat them as a mistake to fix.

2. **Update `docs/roadmap.md`** (always):
   - Check off completed items. Add newly discovered tasks under the right phase.
   - Rewrite **Next up** as 1–3 concrete next actions. Mark user-only actions (user action).
   - Active OpenSpec changes (`openspec list`): link each from Next up as
     `openspec/changes/<name>/` with its state from `openspec status --change <name>`;
     don't copy its tasks. Drop the link of a change archived this session.
   - Keep any `> Hold:` line under Next up while its condition stands, and remove it once
     the hold is lifted. It names package directories (`` `base/` ``) that must not reach OBS
     yet, what lifts the hold, and why. Add one when the session commits package changes
     that mustn't publish yet (step 6), with what lifts it.
   - If work stopped mid-task, add a single `> In progress:` line under Next up:
     what's done, what's left, and any non-obvious state (e.g. "OBS build of X failing
     at step Y, log excerpt in docs/research/…"). Remove it when the work is finished.

3. **Update other docs only if this session warrants it:**
   - A design choice was made or reversed → `docs/decisions.md`, with a date and a one-line reason.
   - Something was verified by experiment or research → a short note in
     `docs/research/<topic>.md`, plus a way to reproduce it (script in `tests/` if there is one).
     If it proves a spec requirement marked "Verified by: not yet", update that line.
   - A durable convention emerged → put it where it loads only when needed: file-type
     conventions in `.claude/rules/<area>.md`, procedures in a skill, and only hard
     project-wide rules as one line in `CLAUDE.md` (loaded every turn).
   - A workflow changed (tools/, hooks, skills) → update the skill/rule that
     describes it in the same commit.
   - Never record secrets, tokens, or passwords anywhere.

4. **Check.** Run `tools/check` on the changed files and fix errors. If `openspec/`
   changed, `openspec validate --all --strict` must pass. If
   `.claude/hooks/` changed, `python3 .claude/hooks/test_guards.py` must pass.

5. **Commit.** Stage only the session's relevant files by name (no `git add -A`).
   Check that nothing secret or generated is staged (`osc/` is gitignored).
   Write a conventional message (`feat:`, `fix:`, `docs:`, `chore:` …) describing what
   changed and why. End it with the attribution trailer required by the current
   environment, if there is one. Split unrelated changes into separate commits.
   Commit in its own command, never chained with the push: a refused push must not cost
   the commit.

6. **Push, unless held.** A push to `main` is also an OBS write: every package follows
   `main` through scmsync (decisions.md "Source delivery"), so OBS rebuilds and publishes
   each package whose directory the push changes. First run `tools/push-check`, which lists
   the packages the push would publish and checks them against the roadmap's `> Hold:` lines:
   - `result=hold` (exit 3): don't push. The commits stay local, and nothing later in the
     session pushes them either, docs commits included (they would carry the held ones).
     Report which packages are held and what lifts the hold.
   - `result=push`: run `git push origin HEAD` as its own command. If it publishes packages
     (`publish` lines), name them when you report. If the push fails or is refused (auth,
     rejected, a permission check), report it and leave the commits local; don't retry it
     another way.
   - `result=nothing`: nothing to push.
   Don't force-push. Don't reorder or split commits to get around a hold.

7. **Report to the user** in at most 5 lines: what was finished, what's next (from
   Next up), whether it was pushed (or held, and why), and anything that needs their action. Suggest `/clear` or a new
   session before the next task.
