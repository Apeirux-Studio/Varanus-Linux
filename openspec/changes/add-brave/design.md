# Design: add-brave

## Context

Motivation: proposal.md "Why". Requirements: `specs/web-browser`, `specs/vendor-repos`. Choice
of Brave and its repo: decisions.md "Browser". D1 and D7 are recorded as decisions.md "Brave
install" and "GLib app index" (2026-12-16). Rescoped 2026-12-16 (user): the installer app
picker and dock pins by role are later changes; D3 and D8 make vendor repos work in general.

Today the three Varanus repos reach the installed system through the image profile
(`installer/profile.json`, `software.extraRepositories` with `gpgFingerprints`), and the
product file (`installer/varanus.yaml`, `mandatory_packages`) names the packages from them.
Past VM runs logged "varanus repos in the target: 3" (4 with the test's local repo), so Agama
keeps extra repos on the target.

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
| Agama writes an extra repo's `.repo` file on the target, including or leaving out `gpgkey` | Not verified: task 4.1 reads it from a VM install |
| Agama imports `/usr/lib/rpm/gnupg/keys/gpg-*` only when `agama-web-server` starts, before any repo is added; never later | Seen 2026-12-16 (`strings agama-web-server`, installer journal; docs/research/installer-app-selection.md) |
| `gpgFingerprints` only answers libzypp's "trust this key?" for a key libzypp already holds (normally from `repomd.xml.key`); Brave, LibreWolf and Vivaldi serve none | Seen 2026-12-16, same note |
| The live ISO's key files are named `gpg-pubkey-<short id>-<created, hex>.asc`, one key each | Seen 2026-12-16 (`debugfs ls` of the Agama ISO's root) |
| A key file holding several keys imports all of them | Seen 2026-12-16 (task 3.5, docs/research/installer-app-selection.md): Brave's 3-key file imported all 3 |
| Agama's software page lists only `user_patterns`, under each pattern's category, sorted by order; `selected: true` preselects (Tumbleweed's product does this for `selinux`) | Read 2026-12-16 from the web UI's source map (docs/research/installer-app-selection.md) |
| libzypp makes a pattern solvable from any package that provides `pattern()`, so a pattern RPM in an OBS repo shows up as a pattern | Seen 2026-12-16 (task 2.7): the drift solve installed `pattern:varanus_brave` from a plaindir repo holding only `patterns-varanus-brave`; that Agama lists one from an extra repo: task 3.5 |
| An extra repo that can't be read blocks the install, even if nothing from it is selected | Seen 2026-12-16 (task 3.5): Brave unchecked, Brave's server refused: "Could not read the repositories", Install off, pattern list hidden; "Try again" recovers once it is back |
| Agama accepts the profile's `name` field | Seen 2026-12-16 (task 3.5): in Agama's state; its own zypp root's `.repo` file has no `name`, `gpgcheck` or `gpgkey` (the target's: task 4.1) |
| For a new user, Plasma's opener (`xdg-open`, KDE apps) opens `https` links in Brave with nothing set: Plasma's `kde-mimeapps.list` names Falkon, which isn't installed, so it is skipped | Seen 2026-12-16 in the look VM (task 1.3, `tests/brave/links-in-vm.sh`) |
| `desktop-file-utils` is not installed on Varanus (only GNOME, MATE and Xfce patterns recommend it), so there is no `mimeinfo.cache` and GLib (`gio open`, GTK apps) opens nothing; with it installed, its file trigger builds the cache and GLib picks `brave-browser.desktop` | Seen 2026-12-16, same VM run |

## Goals / Non-Goals

**Goals:**
- The installed system holds the same Brave repo a user would get from Brave's instructions.
- Brave's packages come from Brave, signed by Brave; Varanus pins only which key to trust at install.
- Brave is a choice: checked by default in the installer, and an unchecked Brave leaves
  nothing behind (no package, repo, key or pattern).
- Nothing about Brave in a Varanus meta-package's Requires.
- Any vendor repo without `repomd.xml.key` can be added the same way, and a vendor's key
  change is caught before it breaks installs.

**Non-Goals:**
- More categories and apps in the installer (`add-app-selection`: LibreWolf, gaming, media)
  and dock pins by role: later changes, built on D1 and D9.
- Adding Brave to systems installed before this change (their users follow Brave's instructions).
- The first-boot helper's other browsers (decisions.md "Browser").
- Brave settings, policies or extensions preinstalled for the user.
- Settling the open "image profile or `varanus-repos` package" question; this follows today's way.

## Decisions

**D1. A preselected choice in the installer, through a Varanus pattern.** Brave's repo goes
into the image profile's `extraRepositories` (alias `brave-browser`, URL
`https://brave-browser-rpm-release.s3.brave.com/$basearch`, the keys' fingerprints). A new
`patterns/` package in `:Core` builds `patterns-varanus-brave`, which provides
`pattern() = varanus_brave` with category Internet, a summary, an order and an icon, and
`Requires: brave-browser`. The product file lists it in `user_patterns` with `selected: true`,
not in `mandatory_packages`. Agama shows it checked under Internet; the installer's solver
handles Brave with everything else, shows it in the summary, and fails visibly if it can't get
it. Unchecked, nothing of Brave's is installed. The user's reason: Varanus pushes no browser on
anyone (2026-12-16).
Alternatives: `brave-browser` in `mandatory_packages` (0.2.6 as first built: the user can't say
no); run Brave's two commands in the post script (outside the solver, a 120 MB download in a
step with no progress shown, a failure easy to miss); `Requires: brave-browser` in
`varanus-desktop-kde` (the meta-package would need a third-party repo to install at all, and
removing Brave would take the meta-package); a package that ships the `.repo` file (can't
exist before the install's own solve, and it is the open `varanus-repos` question); a
first-boot browser picker only (no browser at first login, and Brave's download after the
install with no installer progress).

**D9. Patterns exist only during the install.** The post script, after Agama's install:
- removes every installed `patterns-varanus-*` package (nothing requires them);
- clears the auto-installed mark on what they pulled in, as `varanus-unpattern` does
  (docs/research/unpattern.md), so `zypper packages --unneeded` doesn't list Brave and a later
  `zypper rm -u` doesn't offer to remove it;
- if `brave-browser` isn't installed, removes the `brave-browser` repo from the target
  (`zypper rr` in the chroot, or deletes its `.repo` file), so an unchecked Brave leaves no repo
  and no key behind.
The installed system then matches decisions.md "Patterns and recommends": no patterns, Brave as
if the user had installed it. Alternatives: keep the pattern package installed (a later
`zypper rm -u -t pattern` would take Brave and anything else it pulled in; against the
no-patterns rule); leave Brave's repo enabled when unchecked (a third-party repo the user said
no to keeps refreshing).

**D2. The repo file matches Brave's.** If Agama writes the `.repo` file without
`gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc`, the post script puts
that line in, with Brave's name "Brave Browser". With `gpgkey` set, zypper finds Brave's key
itself when a refresh meets an unknown signature, as in Brave's own setup. The `$basearch` form
of the URL is kept if Agama accepts it; otherwise `x86_64` is fixed (Varanus is x86-64 only).

**D3. Which keys to trust, and how the installer gets them.** The keys are Brave's three in
`brave-core.asc` (fetched over HTTPS from Brave's server 2026-12-16; Brave's Linux page lists
no fingerprints): `DBF1A116C220B8C7164F98230686B78420038257` (signs the repo today),
`47D32A74E9A9E013A4B4926C68D513D36A73CD96` and `B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0`
(newer, so a switch to them doesn't break installs from an older ISO).
- `varanus-installer` carries each key as its own file in `installer/vendor-keys/` and installs
  it as `/usr/lib/rpm/gnupg/keys/gpg-pubkey-<short id>-<created>.asc`, the naming the live ISO
  already uses. `varanus-installer` is on the ISO only, so the keys reach Agama's web server
  when it starts, before any network, and never an installed system.
- The image profile keeps the same fingerprints in `gpgFingerprints` as the pin: Varanus
  states once which keys a vendor repo may be signed with.
- The package's `%check` reads the key files (`gpg --show-keys`) and fails unless their
  fingerprints equal the profile's for each vendor repo.
- After the install, `brave-keyring` keeps the keys current on the installed system.
Alternatives: fetch the key in `load-profile` at boot (the network may only come up after the
user sets up Wi-Fi in Agama, which is too late: keys are read once, at web-server start); a
`gpgkey` URL in the profile (`RepositoryConfig` has no such field); `allowUnsigned` (no
signature check at all); keys in a package on installed systems too (Varanus would keep
trusting Brave after the user removes Brave).

**D8. Catching key changes.** `tools/vendor-keys-check` reads the vendor repos from
`installer/profile.json` (every repo not on `download.opensuse.org`) and, for each, fetches
`repomd.xml.asc` and the vendor's published key file. It fails when:
- the repo is signed by a key we don't ship;
- the vendor publishes a key we don't ship (a rotation is coming);
- a shipped key expires within 90 days.
A weekly GitHub workflow runs it, as `recommends-drift.yml` runs the drift tool, and a failure
means: new key file and fingerprint, `varanus-installer` bump, ISO rebuild. The vendor's key URL
for each alias lives in the tool (Brave: `brave-core.asc`). Adding a vendor repo (LibreWolf in
`add-app-selection`) is then: a key file, a profile entry, the key URL in the tool, and the
drift tool's allow-list. Alternatives: no check, rely on Brave publishing new keys early (an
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

**D6. Tests and tools.** `tools/recommends-drift-solve` adds Brave's repo, and solves with the
preselected user patterns as well as the mandatory ones and packages, since a default install
gets them. The VM test's local mirror (`tests/installer/mirror-repos.py`) leaves
Brave out: its repo holds 485 package versions, and the VM uses Brave's server directly. If that
proves slow, the mirror copies the metadata and only the newest `brave-browser` and
`brave-keyring`.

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

- [Brave's server is unreachable during an install] → the install fails, as it does when OBS or
  Tumbleweed's mirrors are down. Agama shows the error; retrying works once it is back.
  Inferred, not tested: it also blocks a user who unchecked Brave, since Agama loads every
  extra repo. That would make Brave's server a dependency of every install, against D1's
  intent. Task 3.5 tests it; if it holds, the user picks a way out before 4.1 (accept it, or
  load Brave's repo only after the choice, if Agama allows it).
- [Brave signs with a key the ISO doesn't have] → installs from that ISO fail until a rebuild.
  Brave already publishes two newer keys, which we ship; D8's weekly check warns of a new one.
- [Agama rejects the profile's `name` field] → `load-profile` would fail at boot; task 3.5
  checks it, and without it the post script sets the name (D2).
- [A trusted third-party repo can ship any package name] → today it has only `brave-browser`,
  `brave-keyring` and `brave-origin`. The drift tool's solve lists any package that comes from
  Brave's repo; task 2.2 makes it fail on another name.
- [Users report profile-lock errors and shader cache crashes with Brave on Tumbleweed
  (decisions.md "Browser", unverified)] → task 4 starts Brave twice and across a new login; a
  fix (for example a launcher flag) gets its own change if it reproduces.
- [`brave-keyring`'s `%post` imports keys in a background loop for up to 10 minutes] → harmless on
  a running system; during the install the target's rpm lock ends with the transaction. Task 4
  checks the keys are in rpm after the first boot.

## Migration Plan

Brave: new installs only. `desktop-file-utils` (D7) reaches installed systems too, with the
`varanus-base` update. Deploy: `varanus-installer` and `varanus-base` version bumps pushed to
`:Core`, then an ISO rebuild in `:Images`, and the weekly key check enabled. Rollback: revert the bumped packages and rebuild
the ISO;
systems already installed keep Brave and its repo, which the user can remove.
