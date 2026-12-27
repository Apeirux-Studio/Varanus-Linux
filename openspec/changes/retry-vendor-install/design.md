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

**D2. Retry (always), with a fresh mirror list.** On a failed try, wait and try again: 3
tries in all, 60 s apart, each still under the 900 s timeout, so the worst case grows from 15 to
about 47 min. Before each retry the step removes `/mnt/var/cache/zypp/raw/<alias>/mirrorlist`
(and its `.cookie`) for every Tumbleweed alias of the target: libzypp keeps a mirror list for
`repo.refresh.delay` minutes (default 10), so without this a retry asks the same mirrors again,
and MirrorCache's list varies between requests (docs/research/installer-app-selection.md
"Vendor install retry": in one run every listed mirror lacked the file, a list fetched the same
day held one that had it). The post log gets `-- vendor <alias>: try N of 3` and the RESULT line
names the try that worked. Alternative: no retry (today's behavior); a retry that keeps the
cached list (1.1 case D2: it repeats the first try).

**D3. Brave's Tumbleweed dependencies installed with the system (picked 2026-12-26, user's
choice C: D2 and this).** The vendor's marker pattern requires the app's dependencies that come
from Tumbleweed (for Brave today `ca-certificates`, `liberation-fonts`, `wget`, `xdg-utils`), never the app itself, so Agama's own solve,
which worked in every run, installs them, and step 6a needs only the vendor's repo. They stay
auto-installed: the app requires them, and they become unneeded if the user removes it.
`tools/vendor-keys-check` (daily, `vendor-keys.yml`) fails when the vendor's newest package
requires a Tumbleweed package the marker lacks. Recorded in docs/decisions.md "Brave install"
(changed 2026-12-26) and "Vendor repos". Why: 1.1 showed zypper drops a repo whose refresh fails
(no fallback to its old cache), and in both add-heroic VM runs of 2026-12-26 no mirror in
MirrorCache's list had the file, so no retry could have helped; Agama's solve did not depend on
those mirrors.
Rejected:
- Old metadata (`zypper --no-refresh` on the last try): works in a container (1.1 case C4), but
  the target's `openSUSE:*` repos hold no metadata when step 6a runs (task 1.2: only
  `mirror-varanus-release` and `varanus-local` have a cache).
- Fetching the failed repo once from `downloadcontent.opensuse.org`: puts installs on openSUSE's
  origin server.

## Risks / Trade-offs

- [Retries lengthen a failed install by up to about 32 min] → only when the app fails; the
  notice still comes at the end.
- [D3's dependency list drifts] → the daily `tools/vendor-keys-check` names a Brave dependency
  the pattern lacks; until the `patterns-varanus` bump, an install falls back to D2.
- [A fresh mirror list can be as bad as the first] → D3 covers Brave; D2 only adds chances.

## Migration Plan

Ships with the next `varanus-installer` and `patterns-varanus` versions through `:Core`,
`:Release` and a rebuilt ISO (`tools/push-images`, user OK). Installed systems are unaffected: the step runs only at install.
