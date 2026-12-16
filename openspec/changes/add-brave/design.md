# Design: add-brave

## Context

Motivation: proposal.md "Why". Requirements: `specs/web-browser`. Choice of Brave and its repo:
decisions.md "Browser". D1 and D7 are recorded as decisions.md "Brave install" and "GLib app
index" (2026-12-16).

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
| For a new user, Plasma's opener (`xdg-open`, KDE apps) opens `https` links in Brave with nothing set: Plasma's `kde-mimeapps.list` names Falkon, which isn't installed, so it is skipped | Seen 2026-12-16 in the look VM (task 1.3, `tests/brave/links-in-vm.sh`) |
| `desktop-file-utils` is not installed on Varanus (only GNOME, MATE and Xfce patterns recommend it), so there is no `mimeinfo.cache` and GLib (`gio open`, GTK apps) opens nothing; with it installed, its file trigger builds the cache and GLib picks `brave-browser.desktop` | Seen 2026-12-16, same VM run |

## Goals / Non-Goals

**Goals:**
- The installed system holds the same Brave repo a user would get from Brave's instructions.
- Brave's packages come from Brave, signed by Brave; Varanus pins only which key to trust at install.
- Nothing about Brave in a Varanus meta-package's Requires.

**Non-Goals:**
- Adding Brave to systems installed before this change (their users follow Brave's instructions).
- The first-boot helper's other browsers (decisions.md "Browser").
- Brave settings, policies or extensions preinstalled for the user.
- Settling the open "image profile or `varanus-repos` package" question; this follows today's way.

## Decisions

**D1. Install through the product and the image profile.** Brave's repo goes into the image
profile's `extraRepositories` (alias `brave-browser`, URL
`https://brave-browser-rpm-release.s3.brave.com/x86_64/`, the key's fingerprints), and
`brave-browser` into the product's `mandatory_packages`. The installer's solver handles Brave
with everything else, shows it in the summary, and fails the install visibly if it can't get it.
Alternatives: run Brave's two commands in the post script (outside the solver, a 120 MB download
in a step with no progress shown, a failure easy to miss); `Requires: brave-browser` in
`varanus-desktop-kde` (the meta-package would need a third-party repo to install at all, break
the container tests and the drift tool without it, and removing Brave would take the
meta-package); a package that ships the `.repo` file (can't exist before the install's own solve,
and it is the open `varanus-repos` question).

**D2. The repo file matches Brave's.** If Agama writes the `.repo` file without
`gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc`, the post script puts
that line in, with Brave's name "Brave Browser". With `gpgkey` set, zypper finds Brave's key
itself when a refresh meets an unknown signature, as in Brave's own setup. The `$basearch` form
of the URL is kept if Agama accepts it; otherwise `x86_64` is fixed (Varanus is x86-64 only).

**D3. Which keys to trust.** `gpgFingerprints` lists the three keys in Brave's `brave-core.asc`
(fetched over HTTPS from Brave's server 2026-12-16; Brave's Linux page lists no fingerprints):
`DBF1A116C220B8C7164F98230686B78420038257` (signs the repo today),
`47D32A74E9A9E013A4B4926C68D513D36A73CD96` and `B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0`
(newer, so a switch to them doesn't break installs from an older ISO). After the install,
`brave-keyring` keeps the keys current.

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

**D6. Tests and tools.** `tools/recommends-drift-solve` adds Brave's repo, since the product now
names `brave-browser`. The VM test's local mirror (`tests/installer/mirror-repos.py`) leaves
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
`:Core`, then an ISO rebuild in `:Images`. Rollback: revert the bumped packages and rebuild
the ISO;
systems already installed keep Brave and its repo, which the user can remove.
