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
