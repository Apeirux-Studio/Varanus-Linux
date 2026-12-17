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
Result 2026-12-17: 23 pass, 0 fail (`build-out/vendor-post-test.log`); 40 pass, 0 fail with
the checks added in task 6.1 ("Scenarios added for the specs" below).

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

## Dock, links and logout (task 4.2, 2026-12-17)

Checks: `look_brave` in `tests/installer/look-check.sh`, run by `look_check` when Brave is
pinned; clicks go through `tests/installer/look_vm.py click`. Same run command as 4.1
(`BRAVE=on`), with Secure Boot on and with `SECUREBOOT=0`.

What passes in the VM:
- Brave is first in the dock. `xdg-open https://example.org` and `gio open
  https://example.org` as the user each open a Brave window on example.org.
- A dock click opens Brave; closing the window ends Brave; a second click opens it again.
- A logout with Brave open ends Brave cleanly (`exit_type` Normal in its `Preferences`).
  After the new login, the dock opens Brave with no "profile in use" error, and the profile
  lock names this host. This also holds when the host name changes between boots (boot1
  `localhost.localdomain` under kernel-default, boot2 `cachyos` under kernel-cachyos,
  roadmap item 5).

Brave behavior found while writing the checks:
- Brave reopens the last session's tabs by default, even after a clean exit.
- With more than one tab, closing the window asks "Close all tabs?" and Brave keeps running.
  The test clears `Default/Sessions` between steps so each step starts with one tab.
- Plasma restores Brave's window at the next login (session restore).

Core dumps at logout. The first Secure Boot run failed one check, boot2 "core dumps in this
boot": `xdg-desktop-portal-kde` 4 times and `ksecretd` once, SIGABRT, at 15:44:28-29.
That run's journal was overwritten by the rerun (the test empties `build-out/vm/agama-run/`);
the steps below were read from it before then. The journal shows:
1. 15:44:27: the test calls `org.kde.Shutdown.logout` with Brave open.
2. 15:44:28: systemd stops the session's services; Brave exits; KWin stops.
3. In the same second, something D-Bus-activates `xdg-desktop-portal` again. It starts
   `xdg-desktop-portal-kde` and the KWallet secret portal (`ksecretd`). With KWin gone, each
   logs "could not connect to display" and Qt aborts (no platform plugin). systemd restarts
   the KDE portal 4 times, then hits its start limit.

Excerpt (boot2, first Secure Boot run):

```
15:44:27 systemd[1306]: Started [systemd-run] busctl --user --timeout=10 call org.kde.Shutdown /Shutdown org.kde.Shutdown logout.
15:44:28 systemd[1306]: Stopping KDE Wayland Compositor...
15:44:28 systemd[1306]: Stopped KDE Wayland Compositor.
15:44:28 systemd[1306]: Starting Xdg Desktop Portal For KDE...
15:44:28 xdg-desktop-portal-kde[7198]: could not connect to display
15:44:28 xdg-desktop-portal-kde[7198]: This application failed to start because no Qt platform plugin could be initialized. [...]
15:44:28 systemd-coredump[7208]: Process 7198 (xdg-desktop-por) of user 1000 terminated abnormally with signal 6/ABRT, processing...
15:44:29 systemd[1306]: Started dbus-:1.2-org.freedesktop.impl.portal.desktop.kwallet@11.service.
15:44:29 ksecretd[7305]: could not connect to display
15:44:29 systemd-coredump[7308]: Process 7305 (ksecretd) of user 1000 terminated abnormally with signal 6/ABRT, processing...
15:44:29 systemd[1306]: plasma-xdg-desktop-portal-kde.service: Start request repeated too quickly.
```

Which client activated the portal is not known (it would need `busctl monitor` during the
logout). Qt's hint in the same lines ("xcb-cursor0 or libxcb-cursor0 is needed") is
misleading: `libQt6Gui6` and `plasma6-workspace` both require `libxcb-cursor0`
(`tools/tw-pkg rdeps libxcb-cursor0`, 2026-12-17). Boot1's logout in the same run, with the
same steps, had no core dump, so this is a timing race in Plasma's logout, inferred, not
reproduced on purpose. Nothing Varanus ships takes part; the user's session has already
ended when it happens.

Test change: `desktop_check` in `tests/installer/agama-vm-test.sh` now lists core dumps whose
process logged "could not connect to display" as a NOTE and fails on any other core dump.
That message only comes from a Qt program that starts with no compositor.

| Run | Checks | Log |
|---|---|---|
| Secure Boot on, first run | 126 pass, 1 fail (the core dumps above) | `build-out/vm/agama-vm-test-4.2-sb.log` |
| `SECUREBOOT=0` | 90 pass, 0 fail | `build-out/vm/agama-vm-test-4.2-nosb.log` |
| Secure Boot on, rerun with the NOTE filter | 127 pass, 0 fail; NOTE boot1: 1 `xdg-desktop-portal-kde` dump after the logout | `build-out/vm/agama-vm-test-4.2-sb2.log` |

The race came back in the rerun, in boot1 this time, and the filter listed it as a NOTE.
The `SECUREBOOT=0` run predates the filter; it had no core dump.

KWallet stays off with Brave (rerun journals, both boots). Brave asks `org.kde.kwalletd6`
for its password store, and `xdg-desktop-portal` probes its secret backend
(`org.freedesktop.impl.portal.desktop.kwallet`, which is `ksecretd`). D-Bus starts the daemon
on each request. Every start read the vendor `kwalletrc` and exited with status 255, as
docs/research/kwallet.md found in a container. The check "KWallet off, no wallet after the
login" (no `kwalletd`/`ksecretd` process left for the user) passed in both boots. The aborted
`ksecretd` of the first run is the same race as the portal: it died before it read its
config, because it had no display.

## Plasma Integration and media controls (task 4.3, 2026-12-17)

By hand in the installed VM: a qcow2 overlay of the 4.2 rerun's disk
(`build-out/vm/agama-run/disk.qcow2`, Secure Boot on, kernel-cachyos), booted as in
`tests/installer/agama-vm-test.sh` plus `-device qemu-xhci -device usb-tablet` for clicks
(`tests/installer/look_vm.py click`). Brave 1.101.66, `plasma6-browser-integration` 6.8.4,
extension Plasma Integration 2.2.1 (`cimiefiiaegbelhefglklhhakcgmhkai`). Screenshots in
`build-out/vm/brave-4.3/shots/`.

Steps, as a user does them:
1. Open the extension's page in the Chrome Web Store
   (`https://chromewebstore.google.com/detail/plasma-integration/cimiefiiaegbelhefglklhhakcgmhkai`).
   Google shows a "Switch to Chrome?" box over the page; "Don't use Chrome" closes it.
2. Click "Add to Brave". Brave warns that it doesn't review extensions and lists the
   permissions, including "Communicate with cooperating native applications"
   (`add-dialog.png`). Click "Add extension". Brave says "Plasma Integration has been added to
   Brave" (`added.png`).
3. Play a video in a tab. The tray shows a media icon; click it to open Plasma's Media Player.

Test video: `ffmpeg -f lavfi -i testsrc2=size=640x360:rate=30 -f lavfi -i sine=frequency=440
-t 120 -c:v libvpx-vp9 -c:a libopus test.webm` and a page titled "Varanus media test" with one
`<video>` element, served from the host with `python3 -m http.server` and opened at
`http://10.0.2.2:PORT/`. Started with a click on the video.

| Check | Result |
|---|---|
| The extension starts Plasma's host with nothing set up | pass: `plasma-browser-integration-host chrome-extension://cimiefiiaegbelhefglklhhakcgmhkai/` runs as the user; its host file is `plasma6-browser-integration`'s `/etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json` (task 1.2) |
| MPRIS players while the video plays | two: `org.mpris.MediaPlayer2.brave.instance1629` (Brave's own, "Brave") and `org.mpris.MediaPlayer2.plasma-browser-integration` ("Brave Web Browser", `kde:pid` 1629, `kde:mediaSrc` the video URL); both `Playing`, title "Varanus media test", length 120 s |
| Plasma's Media Player | pass: one player, title "Varanus media test" and the page's address under it, position and length, play controls (`media-controls.png`). The address comes from the extension's player, so Plasma shows that one and not Brave's own |
| Pause in Plasma's Media Player | pass: the video pauses in Brave; both players report `Paused` (`media-paused.png`) |

Brave also registers its own MPRIS player without the extension (Chromium's built-in media
session). That Plasma's media controls then show Brave's own player is inferred; it wasn't
checked with the extension absent.

## Ship to OBS (tasks 5.1, 5.4, 2026-12-17)

**5.1.** The GitHub webhook had already synced `installer/` and `base/` to `:Core` (source
commits `8843118` and `87a8a7e`), so only the new package needed creating:
`tools/tw osc meta pkg -F obs/packages/patterns-varanus.meta.xml
home:johnny_swingdice:Varanus:Core patterns-varanus`, then its `trigger_services` step in
`.obs/workflows.yml`. Results in `:Core` (`x86_64_v3`), all built and published, 13 of 13
packages green:

| Package | Binary | Note |
|---|---|---|
| `varanus-installer` | `0.2.6-5.1` | OBS shows `vendor-repos.obscpio` among the sources, and the RPM lists `/usr/share/varanus-installer/vendor-repos/brave-browser/` with the `.repo`, the 3 keys, `fingerprints`, `packages` and `pattern`: obs-scm-bridge packs a subfolder the way `tools/local-build` does (task 3.6) |
| `varanus-base` | `0.6.5-2.1` | |
| `patterns-varanus` | `patterns-varanus-brave-0.1.0-1.1` | rpmlint 0 errors, 0 warnings |

**5.4.** `tools/recommends-drift` with no `--local`, on snapshot 20261215: review=0 stale=0.
The Varanus solve (`--keep`) installs `pattern:varanus_brave` and
`patterns-varanus-brave` from `varanus-Core`, `varanus-base-0.6.5-2.1` from `varanus-Core`,
and `brave-browser-1.101.66` and `brave-keyring-1.19` from `brave-browser`.

**5.2.** ISO Build15.3 (rebuild requested 2026-12-17; `varanus-installer` 0.2.6-5.1, agama
25+727), downloaded to `build-out/vm/varanus-iso/15.3/` (sha256 OK). VM test from that ISO
with the published repos only (`MIRROR=1`, no `LOCAL_RPMS`):

| Run | Result | Output |
|---|---|---|
| Secure Boot on | 131 pass, 0 fail, 1 NOTE (the logout portal dump, task 4.2) | `build-out/vm/agama-test-iso-15.3.out` |
| `SECUREBOOT=0` | 94 pass, 0 fail | `build-out/vm/agama-test-iso-15.3-nosb.out` |

Both: the post script installed `brave-browser-1.101.66` from Brave's repo, with Brave's
repo file as Brave writes it and a non-interactive refresh with no key prompt.

**`BRAVE=unreachable` from Build15.3** (Secure Boot on, `MIRROR=1`): 135 pass, 0 fail
(`build-out/vm/agama-test-iso-15.3-brave-unreachable.out`). This is the first run where the test
answers Brave's notice after the MOK one: Agama showed the MOK notice, then after OK Brave's
notice ("Varanus is installed, but an app you picked could not be downloaded from its
publisher: Brave web browser. ... sudo zypper install brave-browser"), and both answers came
back `{"action":"ok"}` (screenshots `mok-notice.ppm`, `vendor-notice.ppm` in
`build-out/vm/agama-run-brave-unreachable/`, checked by eye). Repo and keys were kept; after
the first boot `zypper -n install brave-browser` worked with no key prompt.

## Scenarios added for the specs (task 6.1, 2026-12-17)

Three spec scenarios had no test. `tests/installer/vendor-post-test.sh` now covers them (same
run command as "Post script in a container", with the local 0.2.6 and pattern RPMs; 40 pass,
0 fail, `build-out/vendor-post-test.log`):

| Scenario | What the test does | Result |
|---|---|---|
| web-browser "Brave's own instructions" | on the picked target, Brave's two commands: `zypper addrepo https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo`, then `zypper install brave-browser` | addrepo exit 4, "Repository named 'brave-browser' already exists. Please use another alias.", repo file unchanged; install exit 0, "'brave-browser' is already installed." |
| web-browser "New Brave release" | install the next older Brave from Brave's repo (`--oldpackage`), then `zypper -n dup --no-recommends` | 1.101.63-1 back to 1.101.66-1 from Brave's repo, dup exit 0. Stands in for a real new release, which needs a release after an install |
| vendor-repos "Repo signed by an unknown key" | mode `wrongkey`: `keys/` swapped for a new ed25519 key (`gpg --quick-gen-key`), so Brave's repo is signed by a key the target doesn't trust, as if Brave signed with a key Varanus doesn't pin | keys imported, repo added, `zypper exit 104` (zypper offers Brave's `gpgkey=` key and `-n` declines it); no Brave, none of Brave's 3 keys in rpm, the notice names `sudo zypper install brave-browser`, no pattern left |

## Reported Tumbleweed issues (decisions.md "Browser", 2026-12-17)

| Report (users, before this change) | Result |
|---|---|
| Profile-lock errors from a stale `~/.config/BraveSoftware/Brave-Browser/SingletonLock` | Not reproduced. In every VM run since task 4.2 (Secure Boot on and off, Build15.3 included), Brave starts again after its window is closed and after a logout and login, with no "profile in use", also when the host name changes between boots ("Dock, links and logout"). A crash or power loss with Brave open was not tried |
| Crashes tied to the GPU shader cache (workaround `--disable-gpu-shader-disk-cache`) | Not testable in the VM: QEMU's display has no GPU, so Brave renders in software and no core dump came from Brave in any run. On a real GPU: task 5.3, not yet (user action) |

## Real GPU (task 5.3): not yet

Marked "not yet" (user, 2026-12-17): no hardware run before `add-brave` was archived. Open,
on a real GPU: Brave starts from the dock, plays a video, starts again after a reboot, and no
crash tied to the GPU shader cache (the reported Tumbleweed issue above). The web-browser spec's
"Brave starts reliably" requirement says "On a real GPU: task 5.3, not yet". Run it with the
hardware checks of roadmap item 4 (kernel-cachyos on hardware).
