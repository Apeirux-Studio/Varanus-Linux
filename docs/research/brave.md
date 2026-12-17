# Brave on Varanus (OpenSpec `add-brave`, tested 2026-12-16)

## Brave's documented install with Recommends off (task 1.1)

Run it yourself (needs network):
`docker run --rm -v "$PWD/tests/brave:/t:ro" opensuse/tumbleweed bash /t/install-test.sh`

Setup: a plain `opensuse/tumbleweed` container, whose image sets `solver.onlyRequires` as
Varanus does. The test runs the two commands Brave's Linux page gives for openSUSE
(https://brave.com/linux/, read 2026-12-16):
`zypper addrepo https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo`, then
`zypper install brave-browser`. Result on 2026-12-16: 31 pass, 0 fail (`brave-browser`
1.101.66, `brave-keyring` 1.19). A first run that morning, by hand, had 1.101.63.

| What | Result |
|---|---|
| Repo file written by `addrepo` | `[brave-browser]`, `name=Brave Browser`, `enabled=1`, `autorefresh=1`, `baseurl=https://brave-browser-rpm-release.s3.brave.com/$basearch`, `gpgcheck=1`, `gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc` |
| Keys in `brave-core.asc` | `DBF1A116C220B8C7164F98230686B78420038257` (created 2024-12-19, expires 2032-12-24), `47D32A74E9A9E013A4B4926C68D513D36A73CD96`, `B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0` |
| `zypper -n refresh` of the new repo | refuses the unknown key, exit 4 ("Signature verification failed for repomd.xml") |
| `zypper -n --gpg-auto-import-keys refresh` | exit 0; imports one key, `DBF1 A116 ... 2003 8257`: the key that signs the repo |
| `zypper install brave-browser` | succeeds; 112 new packages in the plain container (a KDE system already has most) |
| Pulled in by Requires | `brave-keyring`, `wget`, `liberation-fonts`, `xdg-utils`, GTK 3, NSS, X11 and Vulkan libraries |
| Weak dependencies of `brave-browser`, `brave-keyring` | none (no Recommends, Suggests, Supplements, Enhances) |
| Vendor | `Brave Software, Inc.` (`brave-keyring` has none) |
| Repo file after the install | unchanged; no other Brave repo file |
| `/etc/cron.daily/brave-browser` | `exit 0` before anything else (the Chrome-style repo setup is switched off) |
| `/usr/lib/sysctl.d/53-brave.conf` | only comments |
| `brave-keyring` `%post` | runs `/usr/libexec/brave-key-updater` in the background (up to 10 minutes, until rpm's lock is free): removes old Brave keys, imports `/etc/pki/rpm-gpg/RPM-GPG-KEY-brave*` (release, beta, nightly). 6 Brave keys in rpm after the install |
| Desktop files | `brave-browser.desktop` visible, `Icon=brave-browser`, handles `x-scheme-handler/http(s)`; `com.brave.Browser.desktop` has `NoDisplay=true` |
| `brave-browser` `%post` | installs its icons with `xdg-icon-resource`, adds itself to `/usr/share/applications/defaults.list` only if that file exists |

- Brave's install works with Recommends off: nothing it needs comes through a weak dependency.
- Without `--gpg-auto-import-keys` a non-interactive first refresh fails. An installer must
  trust Brave's key up front (the image profile's `gpgFingerprints`, design.md D3 of
  `add-brave`).
- Key changes reach installed systems through `brave-keyring` updates, signed with the
  current key. Inferred from the scriptlet, not seen through a real key change.
- Brave's packages don't edit repos, sysctl or cron behavior on Tumbleweed.
- `brave-browser.desktop` is the name the look's dock pin uses (`desktop-kde-look`, "Pinned apps").

Sources: https://brave.com/linux/; Brave's repo metadata
(`https://brave-browser-rpm-release.s3.brave.com/x86_64/repodata/`); the installed packages'
scriptlets and files.

## Where Brave finds native messaging hosts (task 1.2)

Run it yourself (needs network):
`docker run --rm -v "$PWD/tests/brave:/t:ro" opensuse/tumbleweed bash /t/native-messaging-test.sh`

Setup: `brave-browser` 1.101.66 from Brave's repo and `plasma6-browser-integration` 6.8.4 in a
plain Tumbleweed container. A test extension calls
`chrome.runtime.connectNative("org.kde.plasma.browser_integration")` in headless Brave, under
`strace`, with Brave's verbose log on. Result on 2026-12-16: 10 pass, 0 fail.

| What | Result |
|---|---|
| System directory Brave reads | `/etc/opt/chrome/native-messaging-hosts` (Google Chrome's), not Chromium's `/etc/chromium/native-messaging-hosts`: strace shows no access to the Chromium one |
| Brave's log | `Found manifest for native messaging host org.kde.plasma.browser_integration at /etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json` |
| Plasma's file there | shipped by `plasma6-browser-integration`; `path` `/usr/bin/plasma-browser-integration-host` (installed); `allowed_origins` has `cimiefiiaegbelhefglklhhakcgmhkai` (Plasma Integration in the Chrome Web Store) and `dnnckbejblnejeabhcmhklcaljjpdjeh` |
| The test extension | refused ("Access to the specified native messaging host is forbidden"): its ID isn't in `allowed_origins`, so Brave found and read the file first |
| Per-user directory | `~/.config/google-chrome/NativeMessagingHosts` (same source; not tested) |

Source: Brave's `app/brave_main_delegate.cc` (brave-core `master`, read 2026-12-16) overrides
Chromium's `DIR_NATIVE_MESSAGING` with `/etc/opt/chrome/native-messaging-hosts` and
`DIR_USER_NATIVE_MESSAGING` with Chrome's user data directory, "because that's where native
apps will create them". Brave's binary also holds `/etc/chromium/native-messaging-hosts`
(Chromium's default, overridden at start).

- Plasma's own package already puts the host file where Brave reads it. Varanus needs no file
  of its own for Plasma's browser integration (design.md D5 of `add-brave` assumed one).
- Not yet seen end to end: the real extension connecting and Plasma's media controls showing a
  video (task 4.3).

## Which app opens web links (task 1.3)

Run it yourself: in a Varanus KDE VM with a user logged in to Plasma, as root,
`bash links-in-vm.sh USER` (`tests/brave/links-in-vm.sh`; installs Brave with Brave's two
commands if missing). Setup on 2026-12-16: the look VM (`build-out/vm/look/`, overlay reset; the
2026-12-15 `SECUREBOOT=0` install, Tumbleweed 20261214, Plasma 6.8.4, `varanus-desktop-kde`
0.2.0), `brave-browser` 1.101.66, a new user `br` with no settings of their own. Result: 7 pass,
0 fail.

| What | Result |
|---|---|
| Apps handling `https` before Brave | none |
| After Brave | `brave-browser.desktop` and `com.brave.Browser.desktop` (`NoDisplay`) |
| Plasma's `/usr/share/applications/kde-mimeapps.list` (`plasma6-desktop`) | `x-scheme-handler/http(s)=org.kde.falkon.desktop`; Falkon isn't installed |
| `BrowserApplication` in kdeglobals, `~/.config/mimeapps.list` | not set, none |
| `xdg-open https://example.org` (Plasma: `kde-open`, as Konsole and KDE apps do) | Brave opens the page (screenshot `build-out/vm/look/shots/br-xdg-open.png`) |
| `desktop-file-utils` installed | no: Recommends off, and nothing Varanus installs requires it |
| `/usr/share/applications/mimeinfo.cache` | missing (only `desktop-file-utils`'s file trigger runs `update-desktop-database`) |
| `gio mime x-scheme-handler/https` without the cache | "No default applications"; `gio mime text/html` lists no registered app at all |
| `gio open https://example.org` without the cache (GLib's opener, as GTK apps use) | exits 0, opens nothing: no Brave, no dialog |
| After `zypper install desktop-file-utils` (0.29) | its file trigger builds the cache; GLib's default for `https` and `text/html` is `brave-browser.desktop`; `gio open` opens Brave |
| `xdg-mime query default x-scheme-handler/https` | awk error from xdg-utils' KDE branch (two desktop files match), then `com.brave.Browser.desktop`; doesn't affect `xdg-open` |

- Through Plasma's opener Brave is the default with nothing set: Plasma skips the Falkon entry,
  since Falkon isn't installed. No vendor `mimeapps.list` is needed for KDE apps.
  So Varanus sets nothing for the default browser and `varanus-desktop-kde` is unchanged
  (add-brave design.md D4); a browser the user picks in System Settings wins, as on any Plasma
  system.
- Through GLib, no app opens links (or any file type GLib resolves by registered apps) while
  `desktop-file-utils` is missing. On stock Tumbleweed only `patterns-gnome-gnome_basis`,
  `patterns-mate-mate_basis` and `patterns-xfce-xfce_basis(_wayland)` recommend it
  (`tools/tw-pkg rdeps desktop-file-utils`, 2026-12-16). Not tested: Flatpak apps (the OpenURI
  portal) and Electron apps.

## Post script in a container (task 3.9, 2026-12-17)

The package review of task 3.9 and a run of the real post script found three bugs in step 6a
that its text checks (`tests/installer/install-test.sh`) could not catch. Each would have
stopped Brave from installing or updating, or left Brave's keys behind. All three are fixed in
`varanus-installer` 0.2.6 (not yet on OBS).

Run (after `tools/local-build installer` and `tools/local-build patterns`):
`docker run --rm --privileged -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro"
opensuse/tumbleweed bash /t/vendor-post-test.sh`. It runs `varanus-post.sh` with a stub
`agama` against a 37-package Tumbleweed target at `/mnt` (from `ftp.fau.de`), in three modes.
Result 2026-12-17: 23 pass, 0 fail (`build-out/vendor-post-test.log`).

| What | Result |
|---|---|
| `zypper addrepo <Brave's URL>` (Brave's own command), plain root or `--root` | writes `autorefresh=1` |
| `zypper --root R addrepo <local copy of the same file>` | writes `autorefresh=0`: Brave's repo would never refresh, so `zypper dup` would bring no Brave updates. Bug in the first step 6a, which copied the file |
| `zypper --root R addrepo -f <local copy>` | the same file, byte for byte, as Brave's command by URL. Step 6a now uses this |
| `zypper --root /mnt -n --no-recommends install ...` | exit 2, "The flag --no-recommends is not known": it is an `install` option. Bug in the first step 6a; now `install --no-recommends` |
| `rpm -q --whatprovides "pattern() = varanus_brave"` (rpm 4.20.1) | exit 1 with the pattern installed: rpm doesn't match a versioned capability. Step 6a never saw Brave as picked. Now: list `--whatprovides 'pattern()'` with `[%{=NAME} %{PROVIDENAME} %{PROVIDEVERSION}]` and match the value |
| Step 6a's `fingerprints` read with `tr -d '[:space:]'` | joined the three lines into one, so the not-picked cleanup removed 1 of 3 Brave keys. Now `tr -d ' \t\r'` |
| `zypper --root R refresh` while a `zypper shell` holds the live system's `/run/zypp.pid` | exit 0: the live system's lock doesn't stop a `--root` zypper. The review feared Agama's lock would block step 6a (exit 7); not so in a container. Agama's own case: task 4.1 |
| Picked mode | Brave installed, `zypper exit 0`; repo file as Brave's command writes it; key `20038257` in rpm; no pattern package; `brave-browser` not in `AutoInstalled`; nothing running in or mounted on `/mnt`; then `zypper --root /mnt -n refresh brave-browser` with no key prompt |
| Not picked, a Brave repo file and 3 keys planted | all 4 removed |
| Picked, Brave's server refused (`/etc/hosts`) | `zypper exit 104`; repo file and keys kept; no Brave; the notice (`varanusVendorNotice`) names `sudo zypper install brave-browser`; no pattern package |

Not covered here (task 4.1): whether `zypper --root /mnt` on the live ISO sees the target's
Tumbleweed repos (the `openSUSE-repos-Tumbleweed` service; this test's target has a plain
`repo-oss`), Agama's own zypp lock during post scripts, and `brave-keyring`'s background
updater in a full install (here no process was left in the target).
Also seen: obs-build deletes each `.obscpio` after unpacking it (`/usr/lib/build/build`), so
`varanus-installer`'s source RPM lacks `vendor-repos/` (the spec says so).

## Full VM installs (tasks 4.1, 4.1b, 4.1c, 2026-12-17)

Run (local RPMs current as of 2026-12-17, Secure Boot on, Tumbleweed from MirrorCache, the
host on IPv4 only, docs/research/mirrors.md):
`MIRROR=1 LOCAL_RPMS="build-out/installer build-out/base build-out/patterns" BRAVE=on|off|unreachable
tests/installer/agama-vm-test.sh` (three at once, each with its own `PORT` and `MIRROR_PORT`).
Logs: `build-out/vm/agama-vm-test-brave-{on,off,unreachable}.log`, files in
`build-out/vm/agama-run{,-brave-off,-brave-unreachable}/`.

| Mode | Install step | Checks | Brave-specific results |
|---|---|---|---|
| `on` (4.1) | 23 min | 107 pass, 0 fail | Agama loaded 3 Varanus repos and no Brave repo; step 6a: keys imported, repo added, `zypper exit 0`, Brave installed; no process left in the target; `brave-browser-1.101.66-1` from the `brave-browser` repo; repo file as Brave's command writes it; key `20038257` in rpm (6 Brave keys after `brave-keyring`'s updater, as in task 1.1); `zypper -n refresh` with no key prompt; no pattern package; Brave not unneeded; dock pins Brave first |
| `off` (4.1b) | 22 min | 105 pass, 0 fail | no Brave package, repo or key; no pattern package; dock pins Steam, Lutris, Konsole, Dolphin |
| `unreachable` (4.1c) | 21 min | 110 pass, 0 fail | `zypper exit 104`, repo and keys kept, no Brave; after the first boot `zypper -n install brave-browser` exit 0 with no key prompt; then the same repo and key checks as `on` pass |

Settled by these runs (open after task 3.9):
- `zypper --root /mnt` on the live ISO sees the target's Tumbleweed repos (the
  `openSUSE-repos-Tumbleweed` service): Brave's Tumbleweed dependencies were found.
- Agama's own zypp lock doesn't block step 6a.
- `brave-keyring`'s background updater had ended before unmount ("processes left in the
  target: none").
- Two notices with Secure Boot on: Agama shows one question at a time, oldest first. The MOK
  notice (step 3b) shows first; after its OK, Brave's notice shows
  (`build-out/vm/agama-run-brave-unreachable/mok-notice-ok.ppm`). The test now takes Brave's
  screenshot and answers it after the MOK notice; that changed check has not run yet.
