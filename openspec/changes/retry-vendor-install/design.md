# Design

## Context

Step 6a of `installer/varanus-post.sh` runs, per picked vendor app, `timeout 900 zypper
--root /mnt -n install --no-recommends <pkgs>` once and judges it by `rpm -q`. zypper first
refreshes every enabled repo of the target. Observed on 2026-12-26
(docs/research/installer-app-selection.md "Task 4.1, first run"): zypper fetched fresh
metadata for every Tumbleweed repo of the target (the `openSUSE` service's `openSUSE:*`
aliases, on `cdn.opensuse.org`), `repo-oss` failed (a file of the new snapshot missing on
`mirror.siena.edu`, present on `downloadcontent.opensuse.org`), and the repo was skipped. The
mirror still lacked the file more than an hour later. libzypp already moves a failed package
download to the next mirror in MirrorCache's list (docs/research/mirrors.md); a failed
metadata refresh evidently did not recover that way here.

## Goals / Non-Goals

**Goals:** a short network or mirror fault no longer costs the user a picked vendor app; a
lagging Tumbleweed mirror costs it only when a package the app needs is really unavailable.
**Non-Goals:** fixing Tumbleweed's mirrors; changing how Agama installs the system; retries for
anything but the vendor step.

## Decisions

**D1. Experiment first.** `tests/installer/vendor-fallback-exp.sh` (container, local HTTP
server standing in for a Tumbleweed mirror whose `repomd.xml` names a missing file) answers:
(a) does zypper use a repo's old cached metadata when its refresh fails, or drop the repo;
(b) after a real Agama install (a kept `agama-vm-test.sh` disk), does the target hold usable
Tumbleweed metadata under the aliases the post script sees; (c) with a mirror list, does a
second refresh try another mirror. Results go in docs/research/installer-app-selection.md.

**D2. Retry (always).** On a failed try, wait and try again: 3 tries in all, 60 s apart, each
still under the 900 s timeout, so the worst case grows from 15 to about 47 min; the post log
gets `-- vendor <alias>: try N of 3` and the RESULT line names the try that worked. The
values are a starting point; D1 (c) may change them. Alternative: no retry (today's
behavior).

**D3. A fallback that does not wait for the mirror (picked after D1).** Candidates:
- Use old metadata: if D1 (a) and (b) say zypper keeps a failed repo's cache and the target
  has one, nothing more is needed beyond letting zypper use it.
- Install the app's Tumbleweed dependencies during Agama's install: the vendor's marker
  pattern requires them (for Brave today `liberation-fonts`), so Agama's own solve, which
  worked, brings them, and step 6a needs only the vendor's repo. Costs: a list to keep in step
  with each Brave release (a check in the daily vendor workflow), and it changes decisions.md
  "Brave install" ("the marker requires nothing"): user's choice via /decide.
- Fetch the failed repo once from the origin (`downloadcontent.opensuse.org`) as a temporary
  repo. Rejected unless D1 finds nothing else: it puts installs on openSUSE's origin server.

## Risks / Trade-offs

- [Retries lengthen a failed install by up to about 32 min] → only when the app fails; the
  notice still comes at the end.
- [D3's dependency list drifts] → the daily check names a Brave dependency the pattern lacks.
- [Inferred, not verified: MirrorCache keeps sending a host to the same lagging mirror] → D1 (c).

## Migration Plan

Ships with the next `varanus-installer` version through `:Core`, `:Release` and a rebuilt ISO
(`tools/push-images`, user OK). Installed systems are unaffected: the step runs only at install.
