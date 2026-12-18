#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-desktop-kde in a throwaway Tumbleweed container, Requires only (the
# image sets solver.onlyRequires, as Varanus does). About 1000 packages: it takes minutes.
# Run from the repo root after tools/local-build for settings, secureboot, base, cpu-check,
# needs-x86-64-v3-cpu, desktop-kde and the look's parts (klassy, plasma-panel-colorizer,
# beautyline-icon-theme, plasma-theme):
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-desktop-kde:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Needs network: Brave comes from Brave's own repo (brave-browser-rpm-release.s3.brave.com).
# There is no boot here: the SDDM login, the Plasma session and mounting a drive are
# checked on the installed system (tests/installer/agama-vm-test.sh).
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
pkgs() { rpm -qa --qf '%{NAME}\n' | LC_ALL=C sort -u; }

image_patterns=$(pkgs | grep '^patterns-')
zypper -n -q ref >/dev/null
zypper -n -q --no-gpg-checks in --no-recommends NetworkManager \
  /rpms/settings/varanus-settings-[0-9]*.noarch.rpm \
  /rpms/secureboot/varanus-secureboot-[0-9]*.noarch.rpm \
  /rpms/base/varanus-base-[0-9]*.noarch.rpm \
  /rpms/cpu-check/varanus-cpu-check-[0-9]*.noarch.rpm \
  /rpms/needs-x86-64-v3-cpu/varanus-needs-x86-64-v3-cpu-[0-9]*.x86_64.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-settings-[0-9]*.noarch.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-look-[0-9]*.noarch.rpm \
  /rpms/klassy/klassy-[0-9]*.x86_64.rpm \
  /rpms/plasma-panel-colorizer/plasma-panel-colorizer-[0-9]*.x86_64.rpm \
  /rpms/beautyline-icon-theme/beautyline-icon-theme-[0-9]*.noarch.rpm \
  /rpms/plasma-theme/varanus-plasma-theme-[0-9]*.noarch.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-[0-9]*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-desktop-kde varanus-base | tr '\n' ' ')($(pkgs | wc -l) packages)"

# Spec desktop-kde, "Default KDE apps", plus VLC and Myrlyn (decisions.md).
apps=(dolphin konsole kate ark gwenview okular spectacle kcalc discover6
      plasma6-systemmonitor kwalletmanager vlc myrlyn)
for p in "${apps[@]}" sddm-qt6 plasma6-session plasma6-nm plasma6-nm-openvpn plasma6-pa bluedevil6; do
  check "installed: $p" quiet rpm -q "$p"
done
# GTK apps, removable drives, media, location (decisions.md "Desktop Recommends").
for p in gvfs gvfs-backends gvfs-fuse xdg-desktop-portal-gtk gtk3-metatheme-breeze6 \
         gtk4-metatheme-breeze6 adwaita-fonts adwaita-icon-theme cantarell-fonts udisks2 geoclue2 \
         gstreamer-plugins-good gstreamer-plugins-bad phonon-vlc-qt6; do
  check "installed: $p" quiet rpm -q "$p"
done
check "no varanus-gaming" not quiet rpm -q varanus-gaming
# Plasma links the client library libpackagekitqt6-2; only the daemon and backends must be absent.
check "no PackageKit daemon or backend" not grep -qE '^PackageKit|packagekit-backend|backend-packagekit' <<<"$(pkgs)"
# The image itself has patterns installed; the hwcaps one comes from zypp on a v3 CPU.
new=$(comm -13 <(echo "$image_patterns") <(pkgs | grep '^patterns-') | grep -v '^patterns-glibc-hwcaps-x86_64_v3$')
check "no patterns added${new:+: $new}" test -z "$new"

# Login: SDDM behind display-manager.service, with a driver for the X11 greeter's input.
check "display-manager.service enabled" quiet systemctl is-enabled display-manager.service
check "default target is graphical.target" test "$(systemctl get-default)" = graphical.target
check "default display manager is sddm" \
  grep -q sddm <<<"$(readlink -f /usr/lib/X11/displaymanagers/default-displaymanager)"
check "libinput X driver for the SDDM greeter" test -e /usr/lib64/xorg/modules/input/libinput_drv.so
check "a Plasma Wayland session file" test -e /usr/share/wayland-sessions/plasmawayland.desktop
# With no theme, SDDM's built-in one hides the password field (docs/research/desktop-kde.md).
theme=$(sed -n 's/^Current=//p' /usr/lib/sddm/sddm.conf.d/*.conf)
check "login theme is breeze (got: $theme)" test "$theme" = breeze
check "and it is installed" test -s /usr/share/sddm/themes/breeze/Main.qml
check "pam_kwallet in SDDM's PAM stack" \
  quiet grep -rqs pam_kwallet /etc/pam.d /usr/lib/pam.d --include='sddm*' --include='common-*'

# desktop-data (a KDE pattern Requires) is left out: it brings the openSUSE wallpapers, and
# Plasma has its own menu file. The app menu must still build without it.
check "no openSUSE wallpapers" not quiet rpm -q wallpaper-branding-openSUSE
menu=$(XDG_MENU_PREFIX=plasma- QT_QPA_PLATFORM=offscreen kbuildsycoca6 --noincremental --menutest 2>&1)
check "Plasma's app menu lists Dolphin and Konsole" \
  test "$(grep -cE 'org\.kde\.(dolphin|konsole)\.desktop' <<<"$menu")" -ge 2

check "KWallet off by default" grep -qx 'Enabled=false' /etc/xdg/kwalletrc
# Baloo default (openspec add-baloo-default): read as a new user with the login profile's
# XDG_CONFIG_DIRS, which names /usr/etc/xdg (docs/research/baloo.md).
login_dirs=$(bash -lc 'echo "$XDG_CONFIG_DIRS"')
baloo_home=$(mktemp -d)
baloo() { HOME=$baloo_home XDG_CONFIG_DIRS=$login_dirs QT_QPA_PLATFORM=offscreen \
            balooctl6 config list "$1" 2>/dev/null; }
check "Baloo's vendor file is in varanus-desktop-kde-settings" \
  test "$(rpm -qf --qf '%{NAME}' /usr/etc/xdg/baloofilerc)" = varanus-desktop-kde-settings
check "login profile's XDG_CONFIG_DIRS names /usr/etc/xdg ($login_dirs)" \
  grep -qw /usr/etc/xdg <<<"${login_dirs//:/ }"
check "file search: content indexing off" test "$(baloo contentIndexing)" = no
check "file search: ~/Games excluded" grep -qx "\s*$baloo_home/Games/" <<<"$(baloo excludeFolders)"
check "file search: Steam's folder excluded" \
  grep -qx "\s*$baloo_home/.local/share/Steam/" <<<"$(baloo excludeFolders)"
mkdir -p "$baloo_home/.config"
printf '[General]\nonly basic indexing=false\n' > "$baloo_home/.config/baloofilerc"
check "a user's baloofilerc wins (content indexing on)" test "$(baloo contentIndexing)" = yes
rm -f "$baloo_home/.config/baloofilerc"
check "flathub is a system remote" grep -qw flathub <<<"$(flatpak remotes --system 2>/dev/null)"
check "Myrlyn's root wrapper has sudo" bash -c 'test -x /usr/bin/myrlyn-sudo && command -v sudo >/dev/null'
check "xdg-open for links from apps and games (varanus-base)" quiet command -v xdg-open
check "pkexec for GameMode (varanus-base)" quiet command -v pkexec
check "location sources off (varanus-settings)" test -s /etc/geoclue/conf.d/20-varanus-location.conf
# Plasma's browser integration reaches Brave with no Varanus file (openspec add-brave design.md
# D5): Brave reads Google Chrome's system directory, where Plasma's own package puts its host
# (docs/research/brave.md). A Plasma update that drops it fails here.
nmh=/etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json
check "Plasma's native messaging host in Chrome's directory ($(rpm -qf "$nmh" 2>&1))" \
  quiet rpm -qf "$nmh"
check "it allows the Web Store's Plasma Integration extension" \
  grep -q '"chrome-extension://cimiefiiaegbelhefglklhhakcgmhkai/"' "$nmh"
host=$(sed -n 's/.*"path" *: *"\([^"]*\)".*/\1/p' "$nmh")
check "and names a host binary that exists (${host:-none})" test -n "$host" -a -x "$host"
# A translation package without locale() is lost in every language with Recommends off, so
# the ones that docs/recommends-baseline.txt skips must provide it.
for p in konsole-part-lang phonon4qt5-lang phonon-vlc-lang; do
  check "$p provides locale()" grep -q '^ *locale(' <<<"$(zypper -n info --provides "$p" 2>/dev/null)"
done
check "no unsatisfied dependencies (rpm -Va)" \
  not grep -q Unsatisfied <<<"$(rpm -Va --nofiles --nodigest --nosignature 2>&1)"

# The look (openspec add-kde-look). The session itself is checked in the VM test.
lnf=$(sed -n 's/^LookAndFeelPackage=//p' /usr/etc/xdg/kdeglobals)
lnf_dir=/usr/share/plasma/look-and-feel/$lnf
check "vendor kdeglobals names the Varanus theme (got: $lnf)" test "$lnf" = io.github.nwyfre.varanus.desktop
check "the theme's Id matches its directory" grep -q "\"Id\": \"$lnf\"" "$lnf_dir/metadata.json"
check "the theme has a layout script" test -s "$lnf_dir/contents/layouts/org.kde.plasma.desktop-layout.js"
check "the theme has a preview" test -s "$lnf_dir/contents/previews/preview.png"
check "Klassy's vendor settings" grep -qx 'WindowCornerRadius=14' /usr/etc/xdg/klassy/klassyrc
# Spec desktop-kde-look "Plain desktop" and "Konsole in the Varanus colors".
check "the theme picks the plain desktop" \
  grep -qx 'Containment=org.kde.desktopcontainment' "$lnf_dir/contents/defaults"
check "Konsole's vendor default profile is Varanus" \
  grep -qx 'DefaultProfile=Varanus.profile' /usr/etc/xdg/konsolerc
check "the Varanus profile uses the Varanus colors" \
  grep -qx 'ColorScheme=Varanus' /usr/share/konsole/Varanus.profile
check "the Varanus Konsole color scheme" test -s /usr/share/konsole/Varanus.colorscheme
check "the layout's launcher icon is installed" \
  test -s /usr/share/icons/hicolor/scalable/apps/varanus-launcher.svg
check "and the layout names it" grep -q '"icon", "varanus-launcher"' \
  "$lnf_dir/contents/layouts/org.kde.plasma.desktop-layout.js"
# Every name in the theme's defaults must be on disk, or Plasma falls back without a word.
# A key this table doesn't know fails, so a new one gets a check too.
group=
while IFS= read -r line; do
  case "$line" in \#*|'') continue ;; \[*) group=$line; continue ;; esac
  key=${line%%=*} v=${line#*=}
  case "$group/$key" in
    '[kdeglobals][KDE]/widgetStyle') f=$(compgen -G "/usr/lib64/qt6/plugins/styles/${v,,}*.so") ;;
    '[kdeglobals][General]/ColorScheme') f=/usr/share/color-schemes/$v.colors ;;
    '[kdeglobals][Icons]/Theme') f=/usr/share/icons/$v/index.theme ;;
    '[plasmarc][Theme]/name') f=/usr/share/plasma/desktoptheme/$v/metadata.json ;;
    '[kcminputrc][Mouse]/cursorTheme') f=/usr/share/icons/$v/cursors ;;
    '[kwinrc][org.kde.kdecoration2]/library') f=/usr/lib64/qt6/plugins/org.kde.kdecoration3/$v.so ;;
    # The decoration's theme name: Klassy has one theme, inside its plugin.
    '[kwinrc][org.kde.kdecoration2]/theme') f=/usr/lib64/qt6/plugins/org.kde.kdecoration3/org.kde.${v,,}.so ;;
    '[ksplashrc][KSplash]/Theme') f=/usr/share/plasma/look-and-feel/$v ;;
    # The desktop containment, a compiled or a QML-only Plasma applet.
    '[Desktop][org.kde.plasma.desktop]/Containment')
      f=$(compgen -G "/usr/lib64/qt6/plugins/plasma/applets/$v.so" ||
        compgen -G "/usr/share/plasma/plasmoids/$v") ;;
    *) f= ;;
  esac
  check "theme default $group $key=$v is on disk${f:+ ($f)}" test -n "$f" -a -e "$f"
done < "$lnf_dir/contents/defaults"
# Every widget the layout script adds must be installed.
while IFS= read -r w; do
  check "layout widget $w is installed" \
    bash -c "test -e /usr/share/plasma/plasmoids/$w -o -e /usr/lib64/qt6/plugins/plasma/applets/$w.so"
done < <(grep -o 'addWidget("[^"]*")' "$lnf_dir/contents/layouts/org.kde.plasma.desktop-layout.js" | cut -d'"' -f2)
check "the CPU, GPU and memory sensors are installed" bash -c \
  'for s in cpu gpu memory; do test -e /usr/lib64/qt6/plugins/ksystemstats/ksystemstats_plugin_$s.so || exit 1; done'
check "Panel Colorizer's C++ plugin is installed" \
  test -e /usr/lib64/qt6/qml/org/kde/plasma/panelcolorizer/libpanelcolorizerplugin.so
# Spec desktop-kde-look "A removed theme part doesn't break the desktop": removing Klassy
# takes only the meta-package with it, as for a default app; removing another part takes the
# look and the meta-package, and nothing else. Dry runs here, for real below.
rm_plan=$(zypper -n rm -D klassy 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 | tr -s ' \n' '\n' |
  sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
check "zypper rm klassy would remove only the meta-package (got: $rm_plan)" \
  test "$rm_plan" = "klassy varanus-desktop-kde "
rm_plan=$(zypper -n rm -D beautyline-icon-theme 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 |
  tr -s ' \n' '\n' | sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
check "zypper rm beautyline-icon-theme would remove only the look and the meta-package (got: $rm_plan)" \
  test "$rm_plan" = "beautyline-icon-theme varanus-desktop-kde varanus-desktop-kde-look "
# Panel Colorizer only Recommends Spectacle (design.md D8 of add-kde-look): removing the
# default app takes the meta-package, as for any default app, but not the widget or the look.
rm_plan=$(zypper -n rm -D spectacle 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 | tr -s ' \n' '\n' |
  sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
check "zypper rm spectacle would remove only Spectacle and the meta-package (got: $rm_plan)" \
  test "$rm_plan" = "spectacle varanus-desktop-kde "

# GStreamer elements for VP9 and Opus; the inspect tool isn't part of the desktop.
zypper -n -q in --no-recommends gstreamer-utils >/dev/null || { echo "FAIL: install gstreamer-utils"; fail=1; }
for e in vp9dec opusdec matroskademux; do
  check "GStreamer element $e" quiet gst-inspect-1.0 "$e"
done

# Spec web-browser "Brave is removable" (openspec add-brave): Brave installed the way the ISO
# does, from Brave's repo; removing it takes only Brave and no Varanus package, and a dup
# doesn't bring it back (nothing of ours requires it, decisions.md "Brave install").
zypper -n -q ar 'https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo' >/dev/null
zypper -n -q --gpg-auto-import-keys ref brave-browser >/dev/null
zypper -n -q in --no-recommends brave-browser >/dev/null || { echo "FAIL: install brave-browser"; fail=1; }
check "brave-browser installed from Brave's repo" quiet rpm -q brave-browser
varanus=$(pkgs | grep '^varanus-')
before=$(pkgs)
zypper -n -q rm brave-browser >/dev/null || { echo "FAIL: remove brave-browser"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing brave-browser removes only Brave (got: $gone)" test "$gone" = "brave-browser "
check "every Varanus package stays ($(wc -l <<<"$varanus"))" test "$varanus" = "$(pkgs | grep '^varanus-')"
dup=$(zypper -n dup -D --no-recommends 2>&1); rc=$?
check "a dry-run dup after that solves" test "$rc" = 0
check "and doesn't bring brave-browser back" not grep -qw brave-browser <<<"$dup"

# Spec "A removed default app stays removed". kate-plugins is part of Kate.
before=$(pkgs)
zypper -n -q rm kate >/dev/null || { echo "FAIL: remove kate"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing kate removes only Kate and varanus-desktop-kde (got: $gone)" \
  test "$gone" = "kate kate-plugins varanus-desktop-kde "
check "KWallet stays off after that" grep -qx 'Enabled=false' /etc/xdg/kwalletrc
check "and file search still skips content" test "$(baloo contentIndexing)" = no
check "and the login theme stays breeze" \
  grep -qx 'Current=breeze' /usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf
dup=$(zypper -n dup -D --no-recommends 2>&1); rc=$?
check "a dry-run dup after that solves" test "$rc" = 0
check "and doesn't bring kate back" not grep -qw kate <<<"$dup"
check "the look stays after removing kate" quiet rpm -q varanus-desktop-kde-look
check "and the vendor theme with it" test -s /usr/etc/xdg/kdeglobals

# Now remove Klassy for real (the meta-package went with Kate): the look stays.
before=$(pkgs)
zypper -n -q rm klassy >/dev/null || { echo "FAIL: remove klassy"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing klassy removes only Klassy (got: $gone)" test "$gone" = "klassy "
check "the look and its vendor theme stay" \
  test -s /usr/etc/xdg/kdeglobals -a -d "$lnf_dir" -a -s /usr/etc/xdg/konsolerc

# Then BeautyLine: the look's defaults go, every default app stays.
before=$(pkgs)
zypper -n -q rm beautyline-icon-theme >/dev/null || { echo "FAIL: remove beautyline-icon-theme"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing beautyline-icon-theme removes only it and the look (got: $gone)" \
  test "$gone" = "beautyline-icon-theme varanus-desktop-kde-look "
check "and the vendor theme files with it" \
  not test -e /usr/etc/xdg/kdeglobals -o -e /usr/etc/xdg/klassy/klassyrc -o -e "$lnf_dir" \
  -o -e /usr/etc/xdg/konsolerc
for p in "${apps[@]}"; do
  [[ $p = kate ]] && continue  # removed above on purpose
  check "still installed: $p" quiet rpm -q "$p"
done
exit $fail
