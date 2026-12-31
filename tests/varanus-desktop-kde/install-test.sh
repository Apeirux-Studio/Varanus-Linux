#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-desktop-kde in a throwaway Tumbleweed container, Requires only (the
# image sets solver.onlyRequires, as Varanus does). About 1000 packages: it takes minutes.
# Run from the repo root after tools/local-build for release, settings, secureboot, repos, update, base, cpu-check,
# needs-x86-64-v3-cpu, branding, firstboot, desktop-kde, the look's parts (klassy,
# plasma-panel-colorizer, beautyline-icon-theme, plasma-theme) and the window widgets
# (applet-window-buttons6, plasma6-window-title-applet):
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-desktop-kde:/t:ro" \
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
# varanus-base requires varanus-release: first the one-time switch from openSUSE-release, as in
# tests/varanus-base/install-test.sh (Conflicts only, so it needs --force-resolution).
zypper -n -q --no-gpg-checks in -y --force-resolution /rpms/release/varanus-release-*.noarch.rpm \
  >/dev/null || { echo "FAIL: switch to varanus-release"; exit 1; }
zypper -n -q --no-gpg-checks in --no-recommends NetworkManager \
  /rpms/settings/varanus-settings-[0-9]*.noarch.rpm \
  /rpms/secureboot/varanus-secureboot-[0-9]*.noarch.rpm \
  /rpms/repos/varanus-repos-[0-9]*.noarch.rpm \
  /rpms/update/varanus-update-[0-9]*.noarch.rpm \
  /rpms/base/varanus-base-[0-9]*.noarch.rpm \
  /rpms/branding/plymouth-branding-varanus-[0-9]*.noarch.rpm \
  /rpms/branding/grub2-branding-varanus-[0-9]*.noarch.rpm \
  /rpms/branding/varanus-wallpapers-[0-9]*.noarch.rpm \
  /rpms/branding/varanus-logos-[0-9]*.noarch.rpm \
  /rpms/cpu-check/varanus-cpu-check-[0-9]*.noarch.rpm \
  /rpms/needs-x86-64-v3-cpu/varanus-needs-x86-64-v3-cpu-[0-9]*.x86_64.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-settings-[0-9]*.noarch.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-look-[0-9]*.noarch.rpm \
  /rpms/klassy/klassy-[0-9]*.x86_64.rpm \
  /rpms/plasma-panel-colorizer/plasma-panel-colorizer-[0-9]*.x86_64.rpm \
  /rpms/beautyline-icon-theme/beautyline-icon-theme-[0-9]*.noarch.rpm \
  /rpms/plasma-theme/varanus-plasma-theme-[0-9]*.noarch.rpm \
  /rpms/firstboot/varanus-firstboot-[0-9]*.noarch.rpm \
  /rpms/applet-window-buttons6/applet-window-buttons6-[0-9]*.x86_64.rpm \
  /rpms/plasma6-window-title-applet/plasma6-window-title-applet-[0-9]*.noarch.rpm \
  /rpms/desktop-kde/varanus-desktop-kde-[0-9]*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-desktop-kde varanus-base | tr '\n' ' ')($(pkgs | wc -l) packages)"
# The rest runs against Tumbleweed and the local RPMs only, as in tests/varanus-base/install-test.sh:
# varanus-repos' service repos would ask for our key and offer OBS's builds.
zypper -n -q mr -d varanus:release >/dev/null || { echo "FAIL: disable the varanus repo"; fail=1; }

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
# Spec desktop-kde, "Command-line clipboard on the desktop" (openspec add-clipboard-cli).
# The copy itself needs a Wayland session: tests/installer/agama-vm-test.sh checks it.
check "installed: wl-clipboard" quiet rpm -q wl-clipboard
check "wl-copy and wl-paste run (--version)" quiet sh -c 'wl-copy --version && wl-paste --version'
# wl-clipboard only Recommends these, for guessing the type of non-text data (design.md D2).
for p in shared-mime-info xdg-utils mailcap; do
  rpm -q "$p" >/dev/null 2>&1 && echo "INFO: wl-clipboard's recommend $p is installed" \
    || echo "INFO: wl-clipboard's recommend $p is not installed"
done
# First-boot helper (decisions.md "First-boot helper"), with the PyQt6 it runs on.
check "installed: varanus-firstboot" quiet rpm -q varanus-firstboot
check "varanus-firstboot's window starts (--help)" \
  quiet env QT_QPA_PLATFORM=offscreen varanus-firstboot --help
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
# SDDM reads the files in name order and the last Current= wins: the look's 60-varanus-look.conf
# names varanus over the settings' Breeze (openspec add-branding, design.md D6).
login_theme() { cat /usr/lib/sddm/sddm.conf.d/*.conf | sed -n 's/^Current=//p' | tail -1; }
theme=$(login_theme)
check "login theme is varanus (got: $theme)" test "$theme" = varanus
check "the settings' fallback is breeze" \
  grep -qx 'Current=breeze' /usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf
check "and Breeze is installed" test -s /usr/share/sddm/themes/breeze/Main.qml
sddm=/usr/share/sddm/themes/varanus
check "the varanus theme's Id matches its directory" grep -qx 'Theme-Id=varanus' "$sddm/metadata.desktop"
check "its main script is there" test -s "$sddm/$(sed -n 's/^MainScript=//p' "$sddm/metadata.desktop")"
dangling=$(find "$sddm" -xtype l | tr '\n' ' ')
check "every link in it resolves${dangling:+ (dangling: $dangling)}" test -z "$dangling"
check "it links each Breeze QML file Breeze's Main.qml loads" bash -c \
  "for f in Main.qml Login.qml Background.qml KeyboardButton.qml SessionButton.qml faces; do test -e $sddm/\$f || exit 1; done"
check "its preview is varanus-wallpapers' image" \
  test "$(rpm -qf --qf '%{NAME}' "$(readlink -f "$sddm/preview.png")")" = varanus-wallpapers
for k in background logo; do
  v=$(sed -n "s/^$k=//p" "$sddm/theme.conf")
  check "theme.conf $k= is on disk (${v:-none})" test -n "$v" -a -s "$v"
done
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
# Spec desktop-kde-look "Varanus lock screen" and "Varanus logo in the launcher and About page".
lock=$(sed -n 's|^Image=file://||p' /usr/etc/xdg/kscreenlockerrc)
check "the lock screen's background is on disk (${lock:-none})" test -n "$lock" -a -s "$lock"
check "System Settings' About page is installed (kinfocenter6)" quiet rpm -q kinfocenter6
logo=$(sed -n 's/^LogoPath=//p' /usr/etc/xdg/kcm-about-distrorc)
# A file, not an icon name: BeautyLine's distributor-logo wins over the name (task 4.4).
check "kcm-about-distrorc names an installed image file (${logo:-none})" \
  test "${logo:0:1}" = / -a -s "${logo:-/none}"
check "and the Varanus website" grep -qx 'Website=https://github.com/Apeirux-Studio/Varanus-Linux' \
  /usr/etc/xdg/kcm-about-distrorc
# Spec desktop-kde-look "Varanus login splash": the theme's splash loads in Qt's qml tool with
# no warning (offscreen, software rendering, so no GPU is needed), and its logo is on disk.
splash=$lnf_dir/contents/splash/Splash.qml
zypper -n -q in --no-recommends qt6-declarative-tools >/dev/null || { echo "FAIL: install qt6-declarative-tools"; fail=1; }
# A wrapper loads it at 1920x1080, moves it to the last stage (the spinner fades out) and
# exits 0 only if it loaded; any QML warning, a missing image included, shows in the output.
qml_dir=$(mktemp -d)
cat > "$qml_dir/run.qml" <<EOF
import QtQuick
Item {
    width: 1920; height: 1080
    Loader { id: splash; anchors.fill: parent; source: "file://$splash"
             onStatusChanged: if (status == Loader.Error) Qt.exit(2) }
    Timer { interval: 3000; running: true
            onTriggered: { splash.item.stage = 5; Qt.exit(splash.status == Loader.Ready ? 0 : 3) } }
}
EOF
qml_out=$(LC_ALL=C.UTF-8 QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  timeout 60 /usr/bin/qml6 "$qml_dir/run.qml" 2>&1); rc=$?
check "Splash.qml loads with no warning (rc $rc${qml_out:+: $qml_out})" test "$rc" = 0 -a -z "$qml_out"
img=$(sed -n 's|.*source: "file://\([^"]*\)".*|\1|p' "$splash")
check "the splash's logo is on disk (${img:-none})" test -n "$img" -a -s "$img"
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
    '[ksplashrc][KSplash]/Theme') f=/usr/share/plasma/look-and-feel/$v/contents/splash/Splash.qml ;;
    '[Wallpaper]/Image') f=/usr/share/wallpapers/$v/metadata.json ;;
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
# The art is a part of the look too (openspec add-branding, design.md D1).
rm_plan=$(zypper -n rm -D varanus-wallpapers 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 |
  tr -s ' \n' '\n' | sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
check "zypper rm varanus-wallpapers would remove only it, the look and the meta-package (got: $rm_plan)" \
  test "$rm_plan" = "varanus-desktop-kde varanus-desktop-kde-look varanus-wallpapers "
# Panel Colorizer only Recommends Spectacle (design.md D8 of add-kde-look): removing the
# default app takes the meta-package, as for any default app, but not the widget or the look.
rm_plan=$(zypper -n rm -D spectacle 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 | tr -s ' \n' '\n' |
  sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
check "zypper rm spectacle would remove only Spectacle and the meta-package (got: $rm_plan)" \
  test "$rm_plan" = "spectacle varanus-desktop-kde "
# Spec desktop-kde-widgets (openspec add-window-applets): both widgets come with the meta, and
# "A removed widget stays removed": removing one takes only it and the meta-package.
for p in applet-window-buttons6 plasma6-window-title-applet; do
  check "installed: $p" quiet rpm -q "$p"
done
for p in applet-window-buttons6 plasma6-window-title-applet; do
  rm_plan=$(zypper -n rm -D "$p" 2>&1 | sed -n '/REMOVED:/,/^$/p' | tail -n +2 | tr -s ' \n' '\n' |
    sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ')
  check "zypper rm $p would remove only it and the meta-package (got: $rm_plan)" \
    test "$rm_plan" = "$p varanus-desktop-kde "
done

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
check "and the login theme stays varanus" test "$(login_theme)" = varanus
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

# Spec desktop-kde-widgets "A removed widget stays removed" (the meta-package went with Kate).
# The local RPMs are in no enabled repo, so a dup can't bring it back here: nothing installed
# may still require it.
before=$(pkgs)
zypper -n -q rm plasma6-window-title-applet >/dev/null || { echo "FAIL: remove plasma6-window-title-applet"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing plasma6-window-title-applet removes only it (got: $gone)" \
  test "$gone" = "plasma6-window-title-applet "
check "nothing installed requires it after that" \
  not quiet rpm -q --whatrequires plasma6-window-title-applet
dup=$(zypper -n dup -D --no-recommends 2>&1); rc=$?
check "a dry-run dup after that solves" test "$rc" = 0
check "and doesn't bring the widget back" not grep -qw plasma6-window-title-applet <<<"$dup"

# Then BeautyLine: the look's defaults go, every default app stays.
before=$(pkgs)
zypper -n -q rm beautyline-icon-theme >/dev/null || { echo "FAIL: remove beautyline-icon-theme"; fail=1; }
gone=$(comm -23 <(echo "$before") <(pkgs) | tr '\n' ' ')
check "removing beautyline-icon-theme removes only it and the look (got: $gone)" \
  test "$gone" = "beautyline-icon-theme varanus-desktop-kde-look "
check "and the vendor theme files with it" \
  not test -e /usr/etc/xdg/kdeglobals -o -e /usr/etc/xdg/klassy/klassyrc -o -e "$lnf_dir" \
  -o -e /usr/etc/xdg/konsolerc -o -e /usr/etc/xdg/kscreenlockerrc -o -e /usr/etc/xdg/kcm-about-distrorc
check "the login theme falls back to breeze, not SDDM's built-in one (got: $(login_theme))" \
  test "$(login_theme)" = breeze -a ! -e "$sddm"
for p in "${apps[@]}"; do
  [[ $p = kate ]] && continue  # removed above on purpose
  check "still installed: $p" quiet rpm -q "$p"
done
exit $fail
