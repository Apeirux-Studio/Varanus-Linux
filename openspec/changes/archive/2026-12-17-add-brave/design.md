# Design: add-brave

## Context

Motivation: proposal.md "Why". Requirements: `specs/web-browser`, `specs/vendor-repos`. Choice
of Brave and its repo: decisions.md "Browser". Recorded in decisions.md (task 3.8,
2026-12-17): D1 and D10 as "Brave install", D2, D3, D8 and D10 as "Vendor repos", D9 in
"Patterns and recommends", D7 as "GLib app index". Rescoped 2026-12-16 (user): the installer app
picker and dock pins by role are later changes; D3 and D8 make vendor repos work in general.
Redesigned 2026-12-16 (user): task 3.5 found that Agama can't start an install while any
extra repo is unreadable, even one nothing is picked from, so Brave's repo is no longer an
Agama repo. The post script installs Brave after the install (D1, D10).

Today the three Varanus repos reach the installed system through the image profile
(`installer/profile.json`, `software.extraRepositories` with `gpgFingerprints`), and the
product file (`installer/varanus.yaml`, `mandatory_packages`) names the packages from them.
Past VM runs logged "varanus repos in the target: 3" (4 with the test's local repo), so Agama
keeps extra repos on the target. Vendor repos don't go into the image profile: Agama loads
only Varanus's and Tumbleweed's repos.

Behavior this design relies on:

| Behavior | Status |
|---|---|
| Brave's `zypper addrepo <brave-browser.repo>` writes `[brave-browser]` with `baseurl=.../$basearch`, `gpgcheck=1`, `gpgkey=.../brave-core.asc`, autorefresh on | Seen 2026-12-16 in a throwaway Tumbleweed container (task 1.1 records it) |
| A non-interactive refresh rejects Brave's key (exit 4); with key import it imports `DBF1 A116 C220 B8C7 164F 9823 0686 B784 2003 8257`, which signs the repo | Seen 2026-12-16, same container |
| `brave-browser` 1.101.63 has no Recommends, Supplements or Suggests; with `solver.onlyRequires` it installs, pulling `brave-keyring`, `wget`, `liberation-fonts`, `xdg-utils` and libraries | Seen 2026-12-16, same container, and in the repo's `primary.xml` |
| `brave-keyring`'s `%post` imports `/etc/pki/rpm-gpg/RPM-GPG-KEY-brave*` into rpm in the background; Brave's key changes come as package updates | Read in the installed scriptlets 2026-12-16 |
| `/etc/cron.daily/brave-browser` exits at once (no repo edits); `/usr/lib/sysctl.d/53-brave.conf` has only a comment | Read 2026-12-16 |
| The visible desktop file is `brave-browser.desktop` (`Icon=brave-browser`, handles `x-scheme-handler/http(s)`); `com.brave.Browser.desktop` is `NoDisplay` | Read 2026-12-16 |
| `plasma6-browser-integration` ships native messaging hosts for Chromium, Chrome, Edge and the Firefox family, none under Brave's name | Read from the RPM file list (`tools/tw-pkg files`) 2026-12-16 |
| Brave reads system-wide native messaging hosts from Google Chrome's `/etc/opt/chrome/native-messaging-hosts`, not Chromium's; it finds Plasma's file there, which allows the Web Store's Plasma Integration | Seen 2026-12-16 (task 1.2, `tests/brave/native-messaging-test.sh`); set in Brave's `app/brave_main_delegate.cc` |
| An extra repo that can't be read blocks the install, even if nothing from it is selected | Seen 2026-12-16 (task 3.5): Brave unchecked, Brave's server refused: "Could not read the repositories", Install off, pattern list hidden; "Try again" recovers once it is back. The reason for D1 as it stands |
| Agama imports `/usr/lib/rpm/gnupg/keys/gpg-*` only when `agama-web-server` starts; `gpgFingerprints` only answers libzypp's "trust this key?" for a key libzypp already holds, and Brave, LibreWolf and Vivaldi serve no `repomd.xml.key` | Seen 2026-12-16 (docs/research/installer-app-selection.md). No longer relied on: Agama loads no vendor repo |
| A key file holding several keys imports all of them (Agama), and Agama accepts a profile repo's `name` but its own `.repo` file leaves out `name`, `gpgcheck` and `gpgkey` | Seen 2026-12-16 (task 3.5). No longer relied on, same reason |
| Agama's software page lists only `user_patterns`, under each pattern's category, sorted by order; `selected: true` preselects (Tumbleweed's product does this for `selinux`) | Read 2026-12-16 from the web UI's source map (docs/research/installer-app-selection.md) |
| Agama lists a pattern RPM from an extra repo under its category, checked when preselected, and the user can uncheck it | Seen 2026-12-16 (task 3.5, `patterns-varanus-brave` from a local repo; screenshots in `build-out/vm/keys-exp/`) |
| libzypp makes a pattern solvable from any package that provides `pattern()`, so a pattern RPM in an OBS repo shows up as a pattern | Seen 2026-12-16 (task 2.7): the drift solve installed `pattern:varanus_brave` from a plaindir repo holding only `patterns-varanus-brave` |
| The live ISO has `zypper`, `rpm` and `gpg2`, so the post script (`chroot: false`) can install into `/mnt` with `zypper --root` using the live system's network | Package list of ISO Build15.1 read 2026-12-16 (`zypper` 1.14.102, `rpm` 4.20.1, `gpg2` 2.5.24). That the install works there: task 4.1 |
| `zypper --root` reads the running system's `zypp.conf`, not the target's vendor drop-in | Not verified; the post script passes `--no-recommends` either way |
| For a new user, Plasma's opener (`xdg-open`, KDE apps) opens `https` links in Brave with nothing set: Plasma's `kde-mimeapps.list` names Falkon, which isn't installed, so it is skipped | Seen 2026-12-16 in the look VM (task 1.3, `tests/brave/links-in-vm.sh`) |
| `desktop-file-utils` is not installed on Varanus (only GNOME, MATE and Xfce patterns recommend it), so there is no `mimeinfo.cache` and GLib (`gio open`, GTK apps) opens nothing; with it installed, its file trigger builds the cache and GLib picks `brave-browser.desktop` | Seen 2026-12-16, same VM run |

## Goals / Non-Goals

**Goals:**
- The installed system holds the same Brave repo a user would get from Brave's instructions.
- Brave's packages come from Brave, signed by Brave; Varanus pins only which key to trust at install.
- Brave is a choice: checked by default in the installer, and an unchecked Brave leaves
  nothing behind (no package, repo, key or pattern).
- No vendor's server can stop Varanus from installing: at worst a picked vendor app is
  missing and the user is told how to add it.
- Nothing about Brave in a Varanus meta-package's Requires.
- Any vendor repo without `repomd.xml.key` can be added the same way, and a vendor's key
  change is caught before it breaks installs.

**Non-Goals:**
- More categories and apps in the installer (`add-app-selection`: LibreWolf, gaming, media)
  and dock pins by role: later changes, built on D1 and D9.
- Adding Brave to systems installed before this change (their users follow Brave's instructions).
- The first-boot helper's other browsers (decisions.md "Browser").
- Brave settings, policies or extensions preinstalled for the user.
- Settling the open "image profile or `varanus-repos` package" question for Varanus's own
  repos; they stay in the image profile.

## Decisions

**D1. A preselected choice in the installer, installed after the install.** A new
`patterns/` package in `:Core` builds `patterns-varanus-brave`, which provides
`pattern() = varanus_brave` with category Internet, a summary, an order and an icon. It
requires nothing: it is a marker for the user's choice, and its description says so. The
product file lists it in `user_patterns` with `selected: true`, not in `mandatory_packages`, so
Agama shows it checked under Internet. Brave's repo is not in the image profile, so Agama never
loads it. After Agama's install, the post script (`chroot: false`, in the live system, which
has the network and `zypper`) checks whether the marker was installed. If it was, the post
script:
- imports Brave's keys from the ISO into the target (`rpm --root /mnt --import`, D3);
- adds Brave's own `brave-browser.repo` to the target with `zypper --root /mnt addrepo -f`
  (D2);
- runs `zypper --root /mnt -n --no-recommends install brave-browser`, which refreshes the
  target's repos and installs Brave with its dependencies from Tumbleweed.
Unchecked, the post script adds nothing. The user's reasons: Varanus pushes no browser on
anyone, and no vendor's server may stop Varanus from installing (2026-12-16).
Alternatives:
- Brave's repo in the image profile and `Requires: brave-browser` in the pattern (built
  first, 2026-12-16): the installer's solver handles Brave and shows progress, but task 3.5
  found that an unreadable extra repo stops every install, even with Brave unchecked.
- The same, accepting that block: Brave's server becomes a dependency of every install.
- `brave-browser` in `mandatory_packages` (0.2.6 as first built): the user can't say no.
- `Requires: brave-browser` in `varanus-desktop-kde`: the meta-package would need a
  third-party repo to install at all, and removing Brave would take the meta-package.
- A package that ships the `.repo` file: it can't exist before the install's own solve, and it
  is the open `varanus-repos` question.
- A first-boot browser picker only: no browser at first login.
- The marker as a pattern repo on the ISO, so installed systems never see it (user,
  2026-12-16: keep it in `:Core`; Risks).

**D9. Patterns exist only during the install.** The post script, after Agama's install:
- removes every installed `patterns-varanus-*` package (nothing requires them);
- clears the auto-installed mark on what they pulled in, as `varanus-unpattern` does
  (docs/research/unpattern.md), so `zypper packages --unneeded` doesn't list those apps and a
  later `zypper rm -u` doesn't offer to remove them. The Brave marker pulls in nothing, and
  `zypper install brave-browser` marks Brave as installed by the user; this step is for the
  patterns `add-app-selection` adds, which require apps from Tumbleweed's repos.
The installed system then matches decisions.md "Patterns and recommends": no patterns, Brave as
if the user had installed it. With Brave unchecked nothing of Brave's was added; the post
script still checks that the target has no `brave-browser` repo and no Brave key.
Alternatives: keep the pattern package installed (a later `zypper rm -u -t pattern` would take
what it pulled in; against the no-patterns rule).

**D2. The repo file is Brave's.** `varanus-installer` ships a byte-for-byte copy of Brave's
`brave-browser.repo` (the file `zypper addrepo` fetches in Brave's instructions:
alias `brave-browser`, name "Brave Browser", `baseurl=.../$basearch`, `gpgcheck=1`,
`gpgkey=.../brave-core.asc`), and the post script adds it to the target with `zypper addrepo
-f`: from a local file zypper writes `autorefresh=0`, and `-f` gives the file Brave's command
writes by URL, `autorefresh=1` (docs/research/brave.md "Post script in a container"). With `gpgkey`
set, zypper finds Brave's key itself when a refresh meets an unknown signature, as in Brave's
own setup. D8 fails when Brave's published file changes.

**D3. Which keys to trust, and how the target gets them.** The keys are Brave's three in
`brave-core.asc` (fetched over HTTPS from Brave's server 2026-12-16; Brave's Linux page lists
no fingerprints): `DBF1A116C220B8C7164F98230686B78420038257` (signs the repo today),
`47D32A74E9A9E013A4B4926C68D513D36A73CD96` and `B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0`
(newer, so a switch to them doesn't break installs from an older ISO).
- Each vendor repo has a folder in `installer/vendor-repos/<alias>/`: the `.repo` copy (D2),
  `keys/` with one key file per key, `fingerprints` (the pin, one per line), `pattern` (the
  marker that triggers it, `varanus_brave`) and `packages` (what to install, `brave-browser`).
  `varanus-installer` installs it under `/usr/share/varanus-installer/vendor-repos/`. The post
  script, the drift tool (D6) and `tools/vendor-keys-check` (D8) read it, and adding a vendor
  (LibreWolf in `add-app-selection`) is a new folder.
- The keys are not put in `/usr/lib/rpm/gnupg/keys/`: Agama loads no vendor repo, so the live
  system never trusts them. `varanus-installer` is on the ISO only, so the keys reach an
  installed system only when the user picks the vendor's app.
- The post script imports the key files into the target's rpm database before it adds the repo,
  so the first refresh trusts Brave's signature with no question and no key from the network.
- The package's `%check` reads the key files (`gpg --show-keys`) and fails unless their
  fingerprints equal `fingerprints`.
- After the install, `brave-keyring` keeps the keys current on the installed system.
Alternatives: `zypper --gpg-auto-import-keys` (trusts whatever key the server sends);
fetching `brave-core.asc` at install time (no pin; the key would come from the same server
as the packages); `allowUnsigned` (no signature check at all); keys in
`/usr/lib/rpm/gnupg/keys/` for Agama (needed only while Agama loaded Brave's repo).

**D10. A failed vendor install doesn't fail the install.** If any step of D1 fails (Brave's
server down, a key Varanus doesn't pin, a broken download, a solver problem), the post script
logs it to `/var/log/varanus-post.log`, keeps Brave's repo and keys on the target (the user
picked Brave), and shows an Agama notice, the way it shows the MOK notice (in the background,
so an unattended install doesn't wait): Brave couldn't be downloaded, and after the restart
`sudo zypper install brave-browser` installs it. Varanus installs either way (user,
2026-12-16). Alternatives: a first-boot service that tries again (a unit and a package to
maintain for a rare case); log only (the user may never learn why Brave is missing).

**D8. Catching key changes.** `tools/vendor-keys-check` reads the vendor folders in
`installer/vendor-repos/` (D3) and, for each, fetches `repomd.xml.asc`, the vendor's published
key file and its published `.repo` file. It fails when:
- the repo is signed by a key we don't ship;
- the vendor publishes a key we don't ship (a rotation is coming);
- a shipped key expires within 90 days;
- the vendor's `.repo` file differs from our copy (D2).
A weekly GitHub workflow runs it, as `recommends-drift.yml` runs the drift tool, and a failure
means: new key file and fingerprint, `varanus-installer` bump, ISO rebuild. The vendor's key URL
and `.repo` URLs for each alias live in the tool (Brave: `brave-core.asc`,
`brave-browser.repo`). Adding a vendor repo (LibreWolf in `add-app-selection`) is then: a
vendor folder, its URLs in the tool, and the drift tool's allow-list. Alternatives: no check, rely on Brave publishing new keys early (an
ISO older than the rotation fails silently for users); check only on each ISO build (OBS
doesn't rebuild the ISO by itself).

**D4. Default browser: nothing to set.** Task 1.3 found Brave the only handler of `https`
links, and Plasma's opener picks it with no setting. Varanus ships no `mimeapps.list`, so a
browser the user picks in System Settings wins as on any Plasma system. If a later default app
claims `https`, a vendor `mimeapps.list` in `varanus-desktop-kde-settings` is the fix.

**D5. Plasma integration: nothing to ship.** Brave reads system-wide native messaging hosts
from Google Chrome's directory, `/etc/opt/chrome/native-messaging-hosts` (task 1.2), and
`plasma6-browser-integration`, which `varanus-desktop-kde` already requires, ships
`org.kde.plasma.browser_integration.json` there. Varanus adds no file. The desktop install test
checks that the file is there and allows the Web Store's Plasma Integration, so a Plasma update
that drops Chrome's directory shows up as a test failure. Alternatives: a Varanus symlink in
Brave's directory (planned before task 1.2; it would duplicate Plasma's file); a file in each
user's Brave profile (writes to home, against the vendor-default rule).

**D6. Tests and tools.** `tools/recommends-drift-solve` solves with the preselected user
patterns as well as the mandatory ones and packages, since a default install gets them, and,
for each preselected marker with a vendor folder (D3), adds that vendor's repo and its
`packages`, as the post script does. The VM test's local mirror
(`tests/installer/mirror-repos.py`) leaves Brave out: its repo holds 485 package versions, and
the VM uses Brave's server directly. If that proves slow, the mirror copies the metadata and
only the newest `brave-browser` and `brave-keyring`.

**D7. GLib's app index.** `varanus-base` gets `Requires: (desktop-file-utils if
libgio-2_0-0)`, next to `(gsettings-backend-dconf if libgio-2_0-0)`: wherever GLib is
installed, `desktop-file-utils`' file trigger keeps `mimeinfo.cache` current, so GTK apps
(and anything that asks GLib) find Brave and every other app by file type. It is in
`varanus-base`, not `varanus-desktop-kde`, because the gap is desktop-agnostic. The drift tool
can't report it (nothing Varanus installs recommends `desktop-file-utils`), so a base install
test checks the cache. Alternatives: a vendor `mimeapps.list` naming Brave (fixes only links,
not other file types, and GLib still lists no registered apps); `update-desktop-database` in a
Varanus scriptlet (duplicates the trigger `desktop-file-utils` already ships).

## Risks / Trade-offs

- [Brave's server is unreachable during an install] → with Brave checked, Varanus installs
  without Brave and the user is told how to add it (D10); with Brave unchecked the install
  never contacts Brave. VM test 4.1c.
- [Brave downloads in the post script, outside Agama's progress] → about 120 MB with no
  progress bar; Agama shows its scripts step running. Agama's required-space figure leaves
  Brave out (about 480 MB). Accepted with D1.
- [The marker pattern is in `:Core`, so an installed system lists `varanus_brave`] →
  installing it there installs nothing; its description says it is the installer's choice
  and how to install Brave instead.
- [`zypper --root` reads the live system's `zypp.conf`, not the target's] → not verified; the
  post script passes `--no-recommends`, so the target's `solver.onlyRequires` holds either way.
- [Brave signs with a key the ISO doesn't have] → Brave is not installed on that install
  (D10) until a rebuilt ISO. Brave already publishes two newer keys, which we ship; D8's weekly
  check warns of a new one.
- [A trusted third-party repo can ship any package name] → today it has only `brave-browser`,
  `brave-keyring` and `brave-origin`. The drift tool's solve lists any package that comes from
  Brave's repo; task 2.2 makes it fail on another name.
- [Users report profile-lock errors and shader cache crashes with Brave on Tumbleweed
  (decisions.md "Browser", unverified)] → task 4 starts Brave twice and across a new login; a
  fix (for example a launcher flag) gets its own change if it reproduces.
- [`brave-keyring`'s `%post` imports keys in a background loop for up to 10 minutes] → under
  `zypper --root` it runs chrooted in `/mnt` and may still be running when Agama unmounts the
  target. Task 4.1 checks the unmount and that the keys are in rpm after the first boot.

## Migration Plan

Brave: new installs only. `desktop-file-utils` (D7) reaches installed systems too, with the
`varanus-base` update. Deploy: `varanus-installer` and `varanus-base` version bumps pushed to
`:Core` with the new `patterns-varanus`, then an ISO rebuild in `:Images`, and the weekly key
check enabled. Rollback: revert the bumped packages and rebuild the ISO; systems already
installed keep Brave and its repo, which the user can remove.
