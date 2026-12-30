# Design

## Context

`firstboot/root codecs` runs these steps: check the pinned key, add `packman` unless the
alias exists, refresh it, then one `zypper -n install --from packman <switch list>
<extras>`, then one `zypper -n install` of OpenH264 from Tumbleweed, then a vendor check
(decisions.md "Packman codecs: Essentials, an explicit switch list in one transaction").
`classify()` turns a failed command into an exit code and a reason line (`!! ...`). The
window picks its text from the exit code (`FALLBACK`, `ADVICE` in `firstboot/varanus-firstboot`).
Today any line starting `Problem: ` gives `EXIT_SOLVER` and "zypper found a dependency
problem". Only a failed refresh removes the repo the run added.

Tumbleweed behavior relied on:
- `zypper -n` stops on a solver problem with exit 4 and changes nothing (2026-12-30,
  `tests/packman/test.sh lag`; packman.md "Tumbleweed moves a library before Packman
  rebuilds").
- The text it prints for a missing library, from the same run: `Problem: 1: nothing
  provides 'libgstreamer-1.0.so.0()(64bit)' needed by the to be installed
  gstreamer-plugins-ugly-codecs-...`. A 32-bit library has no `()(64bit)` suffix.

## Goals / Non-Goals

**Goals:**
- A user who hits Packman lagging Tumbleweed learns what is wrong, that nothing was
  installed, and that trying again later fixes it.
- A failed codecs install leaves no Packman repo the run added, as a failed refresh already
  does.

**Non-Goals:**
- Waiting for, or predicting, Packman's rebuild. The helper doesn't retry by itself.
- Partly switching (installing the codecs that do resolve). D3's single transaction stays.
- Mirrors. Packman's own list adds none (packman.md "Root helper").
- The NVIDIA offer's failures.

## Decisions

### D1: A new exit code for "Packman is behind"

`EXIT_PACKMAN_BEHIND = 10` in `varanus_firstboot.py`. `classify()` returns it when all of
these hold: the command is the `install --from packman` step; the output has a `Problem: `
line; and a "nothing provides" capability in it is a shared library (`lib*.so*`). The reason
line names the first such library: "Packman's codecs need libcodec2.so.1.2, which no
enabled repository provides". Any other solver problem keeps `EXIT_SOLVER` and today's text.

The window's advice for code 10: "Nothing was installed. Packman probably hasn't rebuilt its
codecs for this Tumbleweed yet; try again in a day or two." "Probably", because the same
error comes when the user has disabled the repo that has the library. The fallback reason, for
a helper that printed no `!!` line: "Packman's codecs need a library no enabled repository
provides".

Why a new code: the window chooses its advice by code. Parsing the reason text in the
window instead would tie the window to the root helper's wording.

Alternative: keep `EXIT_SOLVER` and only change its advice text. Rejected: a different
solver problem (for example, a user's own lock) would then be blamed on Packman.

"A day or two" rests on one case: `pm.6` failed 2026-12-28 and `pm.7` worked 2026-12-30
(packman.md "Tumbleweed moves a library before Packman rebuilds"). It's advice, not a promise.

### D2: Remove the added repo after a failed install, only if nothing came from Packman

The install step is wrapped like the refresh. On `Failed`, if this run added `packman` and
no installed package has Packman's vendor (`vf.is_packman_vendor`), remove the repo, then
re-raise. If any package did come from Packman (a commit that failed part way), keep the
repo: removing it would strand those packages without updates.

Alternative: remove whenever the install step fails. Rejected for that partial-commit case.

A failure in the later OpenH264 step doesn't remove the repo: by then the codecs are
Packman's.

### D3: The pinned key stays

`trust()` runs before the repo is added, and the key isn't removed on failure (unchanged).
It is the pinned key, the user picked the offer, and a retry needs it. The `media-codecs`
requirement "Codecs only on request" still holds: the user did pick the offer.

## Risks / Trade-offs

- zypper's wording may change. Then code 10 is no longer chosen and the user sees today's
  generic text, which is still correct. root-test.sh pins the text through task 1.1.
- The fake used in the tests (task 1.1) may not match a real Packman lag exactly. The
  2026-12-28 case can't be replayed now that Packman has `pm.7`.
