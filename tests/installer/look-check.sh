# shellcheck shell=bash
# SPDX-License-Identifier: MIT
# The desktop look in a logged-in Plasma session (openspec add-kde-look, task 5.1). Sourced by
# tests/installer/agama-vm-test.sh, which provides g, as_user, ok, bad, shot, mon, keys, typetext,
# wait_for, greeter_up, plasma_up, W, USERNAME, USERPW, a QMP socket at $W/qmp.sock, a USB
# controller with id xhci, and the screenshot $W/<name>-plasma.ppm taken after the login with no
# app open.
# look_check <name>: $1 names the boot in messages and screenshots. Then look_branding (openspec
# add-branding, specs/desktop-kde-look). With Brave installed it ends with look_brave (openspec
# add-brave task 4.2), which logs the user out and in again.
# look_login <name> (the login screen and Plasma's splash) and look_branding are also used by
# tests/branding/vm-look-sizes.sh.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here

# look_kwin_script <name> <file>: run a KWin script in the user's session; its print() lines
# go to the journal.
look_kwin_script() {
  local id
  id=$(as_user busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss "$2" "$1")
  as_user busctl --user call org.kde.KWin "/Scripting/Script${id#i }" org.kde.kwin.Script run
}

look_check() {
  local n=$1 out want top sw sh geo x y w h row clock
  local py=tests/installer/look_vm.py

  # The theme's settings as the session reads them: ~/.config/kdedefaults (written from the
  # theme's defaults at the first login) is first in the session's XDG_CONFIG_DIRS.
  g 'cat > /var/tmp/varanus-look-read.sh; chmod 755 /var/tmp/varanus-look-read.sh' <<'EOF'
r() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
echo "package=$(cat ~/.config/kdedefaults/package 2>/dev/null) style=$(r kdeglobals KDE widgetStyle)" \
  "colors=$(r kdeglobals General ColorScheme) icons=$(r kdeglobals Icons Theme)" \
  "plasma=$(r plasmarc Theme name) decoration=$(r kwinrc org.kde.kdecoration2 library)/$(r kwinrc org.kde.kdecoration2 theme)"
EOF
  out=$(as_user bash /var/tmp/varanus-look-read.sh)
  # The values of desktop-kde/look-and-feel-defaults.
  want="package=io.github.nwyfre.varanus.desktop style=Klassy colors=Varanus icons=BeautyLine plasma=Varanus decoration=org.kde.klassy/Klassy"
  [ "$out" = "$want" ] && ok "$n: Varanus theme, Klassy style and title bars, Varanus colors and panel theme, BeautyLine icons" \
    || bad "$n: theme settings: $out (want $want)"
  out=$(g "grep -c '/org.kde.klassy.so\$' /proc/\$(pgrep -x kwin_wayland)/maps")
  [ "${out:-0}" -gt 0 ] && ok "$n: kwin_wayland has Klassy's decoration loaded" || bad "$n: Klassy's decoration isn't loaded in kwin_wayland"

  # Spec "Top bar" and "Bottom dock": the widgets in each panel's order. Fixed spacers end the
  # pills; the two around the clock center it (desktop-kde's look-and-feel-layout.js).
  # Plasma writes the file some time after the first login's layout script: on 2026-12-23 the
  # panels were still empty when read right after the login, complete a minute later.
  # shellcheck disable=SC2329  # called through wait_for
  look_panels() {
    panels=$(g "cat /home/$USERNAME/.config/plasma-org.kde.plasma.desktop-appletsrc" | python3 -I "$py" panels)
    grep -q '^top: .\{1,\}' <<<"$panels" && grep -q '^bottom: .\{1,\}' <<<"$panels"
  }
  wait_for 90 look_panels || echo "    (panels still empty after 90 s)"
  echo "    panels: $(tr '\n' ';' <<<"$panels")"
  top="org.kde.plasma.kickoff org.kde.plasma.panelspacer org.kde.plasma.icontasks org.kde.plasma.panelspacer"
  top+=" org.kde.plasma.digitalclock org.kde.plasma.panelspacer org.kde.plasma.systemmonitor"
  top+=" org.kde.plasma.panelspacer org.kde.plasma.systemtray luisbocanegra.panel.colorizer"
  grep -qx "top: $top" <<<"$panels" && ok "$n: top bar: launcher, open apps, clock between two spacers, system monitor, tray, Panel Colorizer" \
    || bad "$n: top bar isn't $top"
  grep -A1 '^top: ' <<<"$panels" | grep -qx 'launchers: ' && ok "$n: the top bar's open apps have no pins" \
    || bad "$n: the top bar's task manager has pins or no launchers key"
  # Design D11: a plain desktop, not the folder view.
  grep -qx "desktop: org.kde.desktopcontainment" <<<"$panels" && ! grep '^desktop: ' <<<"$panels" | grep -qvx "desktop: org.kde.desktopcontainment" \
    && ok "$n: the desktop is the plain desktop (org.kde.desktopcontainment)" \
    || bad "$n: desktops: $(grep '^desktop: ' <<<"$panels" | tr '\n' ' ')"
  grep -qx "bottom: org.kde.plasma.icontasks" <<<"$panels" && ok "$n: bottom dock with the task manager" \
    || bad "$n: no bottom dock with only the task manager"
  [ "$(grep -cE '^(top|bottom|left|right):' <<<"$panels")" = 2 ] && ok "$n: exactly two panels" \
    || bad "$n: $(grep -cE '^(top|bottom|left|right):' <<<"$panels") panels"

  # Spec "Top bar": five pills on the screenshot with no app open (the empty open-apps pill
  # included), their top border 2 px below the screen edge (a floating bar leaves a wider gap),
  # and the clock's pill in the center. It measures 2 to 2.5 px left of center at 1280 wide;
  # the half pixel follows the width of the clock's text.
  out=$(python3 -I "$py" pills "$W/$n-plasma.ppm")
  echo "    pills: $(tr '\n' ';' <<<"$out")"
  row=$(sed -n 's/^row //p' <<<"$out")
  [ "${row:-99}" -le 3 ] && ok "$n: the pills sit at the top edge, not floating (top border at y=$row)" \
    || bad "$n: the pills' top border is at y=${row:-none}, not 2 (floating bar?)"
  [ "$(grep -c '^pill ' <<<"$out")" = 5 ] && ok "$n: five pills: launcher, open apps, clock, system monitor, tray" \
    || bad "$n: $(grep -c '^pill ' <<<"$out") pills on the top bar, not 5"
  clock=$(sed -n 's/^center //p' <<<"$out")
  awk -v c="${clock:-99}" 'BEGIN {exit !(c >= -3 && c <= 3)}' \
    && ok "$n: the clock's pill is centered ($clock px from the screen's center)" \
    || bad "$n: the clock's pill is ${clock:-not found} px from the screen's center (more than 3)"

  # Spec "Pinned apps": the six in order, those installed at the first login only.
  # shellcheck disable=SC2016  # expanded in the guest
  want=$(g 'for a in brave-browser steam net.lutris.Lutris com.discordapp.Discord org.kde.konsole org.kde.dolphin; do
              for d in /usr/share/applications /var/lib/flatpak/exports/share/applications; do
                [ -e $d/$a.desktop ] && { printf "%s " $a.desktop; break; }; done; done')
  pins=$(grep -A1 '^bottom: ' <<<"$panels" | sed -n 's/^launchers: //p')
  [ "$pins" = "${want% }" ] && ok "$n: dock pins the installed apps in order: ${want% }" \
    || bad "$n: dock pins ${pins:-nothing} (want ${want% })"

  # Spec "Maximized window" (top bar and dock) and "Bring it back". A USB tablet gives an
  # absolute pointer that QMP can move; the guest's PS/2 and vmmouse pointers don't move
  # KWin's cursor. It stays plugged in over a reboot.
  g "grep -q 'QEMU USB Tablet' /proc/bus/input/devices" || mon device_add usb-tablet,bus=xhci.0,id=tablet
  g "systemd-run --user -M $USERNAME@ -q --unit=test-look-konsole -- konsole" </dev/null >/dev/null 2>&1
  sleep 8
  g 'cat > /var/tmp/varanus-max.js; chmod 644 /var/tmp/varanus-max.js' <<'EOF'
for (const w of workspace.windowList())
    if (w.normalWindow && w.resourceClass === "org.kde.konsole") { w.setMaximize(true, true); workspace.activeWindow = w; }
EOF
  g 'cat > /var/tmp/varanus-geo.js; chmod 644 /var/tmp/varanus-geo.js' <<'EOF'
for (const w of workspace.windowList())
    if (w.normalWindow && w.resourceClass === "org.kde.konsole") {
        const s = w.output.geometry, f = w.frameGeometry;
        print("VARANUS-GEO " + s.width + " " + s.height + " " + f.x + " " + f.y + " " + f.width + " " + f.height);
    }
EOF
  look_kwin_script "varanus-max-$n" /var/tmp/varanus-max.js >/dev/null; sleep 3
  look_kwin_script "varanus-geo-$n" /var/tmp/varanus-geo.js >/dev/null; sleep 1
  geo=$(g "journalctl -b --no-pager -o cat" | grep '^js: VARANUS-GEO \|^VARANUS-GEO ' | tail -1)
  read -r sw sh x y w h <<<"${geo##*VARANUS-GEO }"
  echo "    maximized Konsole: ${w:-?}x${h:-?} at ${x:-?},${y:-?} on ${sw:-?}x${sh:-?}"
  if [ -n "${h:-}" ]; then
    [ "$w" = "$sw" ] && [ "$y" -gt 0 ] && ok "$n: a maximized window starts below the top bar (y=$y)" \
      || bad "$n: maximized window ${w}x$h at $x,$y covers the top bar or isn't maximized"
    [ $((y + h)) = "$sh" ] && ok "$n: and reaches the bottom screen edge (the dock reserves no space)" \
      || bad "$n: maximized window ends at $((y + h)), the screen at $sh"
  else
    bad "$n: no geometry from the KWin script: $geo"
  fi
  out=$(g "grep -c '/klassy6.so\$' /proc/\$(pgrep -u $USERNAME -x konsole | head -1)/maps")
  [ "${out:-0}" -gt 0 ] && ok "$n: Konsole draws with the Klassy style" || bad "$n: Konsole doesn't have klassy6.so loaded"
  # Design D11: Konsole's session uses the Varanus profile (/usr/etc/xdg/konsolerc).
  out=$(as_user busctl --user call "org.kde.konsole-$(g "pgrep -u $USERNAME -x konsole | head -1")" \
    /Sessions/1 org.kde.konsole.Session profile 2>&1)
  [ "$out" = 's "Varanus"' ] && ok "$n: Konsole runs the Varanus profile" || bad "$n: Konsole's profile: $out"

  # The dock's box at the bottom center: Konsole's flat background when hidden, the icons
  # when shown (1 against 1660 colors in a trial at 1280x800).
  sw=${sw:-1280} sh=${sh:-800}
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" $((sw / 2)) $((sh / 2)) $((sw / 2)) $((sh / 2)) 0.2
  sleep 3; shot "$n-maximized"
  out=$(python3 -I "$py" colors "$W/$n-maximized.ppm" 160 56)
  [ "$out" -le 4 ] && ok "$n: the dock hides behind a maximized window ($out colors in its box)" \
    || bad "$n: the dock still shows over a maximized window ($out colors in its box)"
  # One touch of the edge only shows a glow: push in and slide along it for a second.
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" $((sw / 2)) $((sh - 100)) $((sw / 2)) $((sh - 1)) 0.3
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" $((sw / 2)) $((sh - 1)) $((sw / 2 + 100)) $((sh - 1)) 1
  sleep 1.5; shot "$n-dock-back"
  out=$(python3 -I "$py" colors "$W/$n-dock-back.ppm" 160 56)
  [ "$out" -ge 100 ] && ok "$n: the dock comes back when the pointer pushes at the bottom edge ($out colors)" \
    || bad "$n: the dock didn't come back at the bottom edge ($out colors in its box)"
  echo "  CHECK the screenshots $W/$n-plasma.ppm, $n-maximized.ppm and $n-dock-back.ppm: pills, clock in the center, dock"
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" $((sw / 2)) $((sh / 2)) $((sw / 2)) $((sh / 2)) 0.2
  g "systemctl --user -M $USERNAME@ stop test-look-konsole" </dev/null >/dev/null 2>&1
  look_branding "$n" "$panels"
  [[ " $want " == *" brave-browser.desktop "* ]] && look_brave "$n" "$pins" "$sw" "$sh"
}

# look_login <name>: with SDDM's greeter up, a screenshot of the login screen ($W/<name>-sddm.ppm),
# the Varanus login theme (design.md D6), the password typed, and Plasma's splash (D7) as navy
# frames between the login and the desktop ($W/<name>-plasma-splash/). Needs boot_frame from
# tests/installer/boot-check.sh.
look_login() {
  local n=$1 out d=$W/$1-plasma-splash i cls splash=0 _
  sleep 15; shot "$n-sddm"
  # SDDM's built-in theme (qrc:/theme) would cover the password field with an on-screen keyboard.
  out=$(g "journalctl -b --no-pager -o cat -t sddm-greeter-qt6" | grep 'Loading theme configuration from' | tail -1)
  [[ $out == *'/usr/share/sddm/themes/varanus/'* ]] && ok "$n: login screen uses the Varanus theme" \
    || bad "$n: login theme: ${out:-no theme line in the journal}"
  typetext "$USERPW"; sleep 1; shot "$n-sddm-typed"; keys ret
  rm -rf "$d"; mkdir -p "$d"
  for ((i = 0; i < 20; i++)); do
    read -r cls _ <<<"$(boot_frame "$d" "$i")"
    echo "$i $cls" >> "$d/frames.txt"
    [ "$cls" = splash ] && splash=$((splash + 1))
    [ "$splash" -gt 0 ] && [ "$cls" != splash ] && break
    sleep 0.5
  done
  [ "$splash" -gt 0 ] && ok "$n: Plasma's splash shows after the login ($splash frames)" \
    || bad "$n: no splash frame after the login ($d)"
}

# look_spinner <name>: Plasma's splash spinner turns (design.md D7). After a login the spinner
# shows for under a second before stage 5 fades it, too short for frames about 1.3 s apart
# (add-branding task 5.1), so this runs `ksplashqml --test`, which raises the stage every 2 s:
# quick screenshots in the first stages differ when the spinner turns and are alike when only
# the logo is drawn (a multisampled layer hid the spinner in the VM). Frames in
# $W/<name>-splash-test/.
# A call to org.kde.KSplash just after the login splash quits starts `plasma_waitforname
# org.kde.KSplash` through D-Bus activation, which waits 60 s for a new owner of the name; a
# ksplashqml started in that time gets the call, jumps stages, fades the spinner and quits
# (task 5.1). So this waits for plasma_waitforname to give up first.
look_ksplash_idle() { ! g "pgrep -f 'plasma_waitforname org.kde.KSplash'" >/dev/null 2>&1; }
look_spinner() {
  local n=$1 d=$W/$1-splash-test i f cls splash=0 out _
  rm -rf "$d"; mkdir -p "$d"
  wait_for 75 look_ksplash_idle || echo "  $n: plasma_waitforname org.kde.KSplash still runs after 75 s"
  g "systemd-run --user -M $USERNAME@ -q --collect --unit=test-look-splash -- ksplashqml io.github.nwyfre.varanus.desktop --test" </dev/null >/dev/null 2>&1
  sleep 3
  for ((i = 0; i < 4; i++)); do mon screendump "$(realpath "$d")/$(printf %03d "$i").ppm"; sleep 0.3; done
  sleep 2
  g "systemctl --user -M $USERNAME@ stop test-look-splash" </dev/null >/dev/null 2>&1
  for ((i = 0; i < 4; i++)); do
    f=$(printf '%s/%03d' "$d" "$i")
    read -r cls _ <<<"$(python3 -I "$BOOT_PY" frame "$f.ppm")"
    echo "$i $cls" >> "$d/frames.txt"
    [ "$cls" = splash ] && splash=$((splash + 1))
    magick "$f.ppm" "$f.png" 2>/dev/null && rm -f "$f.ppm"
  done
  if [ "$splash" -ge 2 ]; then
    out=$(awk '$2 == "splash" {printf "%s/%03d.png\n", d, $1}' d="$d" "$d/frames.txt" | xargs magick identify -format "%#\\n" | sort -u | wc -l)
    [ "$out" -ge 2 ] && ok "$n: the splash's spinner turns ($out different frames of $splash)" \
      || bad "$n: all $splash splash frames are alike: no spinner? ($d)"
  else
    bad "$n: ksplashqml --test showed the splash on $splash of 4 frames ($d)"
  fi
}

# How many of the user's sessions are locked.
look_locked() {
  g "for s in \$(loginctl list-sessions --no-legend | awk '\$3 == \"$USERNAME\" {print \$1}'); do
       loginctl show-session \$s -p LockedHint --value; done" </dev/null | grep -c yes
}
# shellcheck disable=SC2329  # called through wait_for
look_is_locked() { [ "$(look_locked)" -gt 0 ]; }
# shellcheck disable=SC2329
look_is_unlocked() { [ "$(look_locked)" = 0 ]; }

# look_branding <name> <panels>: the Varanus splash, lock screen, About page and launcher mark
# as the new user's session reads them (design.md D5, D7), the splash's spinner (look_spinner),
# and screenshots of the lock screen and the About page. <panels> is look_vm.py's panels output.
look_branding() {
  local n=$1 panels=$2 out want
  g 'cat > /var/tmp/varanus-brand-read.sh; chmod 755 /var/tmp/varanus-brand-read.sh' <<'EOF'
r() { kreadconfig6 --file "$1" --group "$2" --key "$3"; }
echo "splash=$(r ksplashrc KSplash Theme)" \
  "lock=$(kreadconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image)" \
  "logo=$(r kcm-about-distrorc General LogoPath)"
EOF
  out=$(as_user bash /var/tmp/varanus-brand-read.sh)
  # The values of desktop-kde/look-and-feel-defaults, kscreenlockerrc and kcm-about-distrorc.
  want="splash=io.github.nwyfre.varanus.desktop lock=file:///usr/share/varanus/backgrounds/background-3840x2160.png logo=/usr/share/icons/hicolor/256x256/apps/distributor-logo-varanus.png"
  [ "$out" = "$want" ] && ok "$n: Varanus Plasma splash, lock screen background and About logo" \
    || bad "$n: branding settings: $out (want $want)"
  g "test -s /usr/share/varanus/backgrounds/background-3840x2160.png" \
    && ok "$n: the lock screen's background is installed" || bad "$n: no lock screen background file"
  g "test -s /usr/share/icons/hicolor/256x256/apps/distributor-logo-varanus.png" && ok "$n: the About logo's image is installed" \
    || bad "$n: no /usr/share/icons/hicolor/256x256/apps/distributor-logo-varanus.png"
  grep -qx 'icon: org.kde.plasma.kickoff varanus-launcher' <<<"$panels" \
    && ok "$n: the launcher button shows varanus-launcher" \
    || bad "$n: launcher icons: $(grep '^icon: ' <<<"$panels" | tr '\n' ' ')"
  g "cat /usr/share/icons/hicolor/scalable/apps/varanus-launcher.svg" | cmp -s - desktop-kde/varanus-launcher.svg \
    && ok "$n: varanus-launcher.svg is the repo's simplified mark" \
    || bad "$n: the installed varanus-launcher.svg differs from desktop-kde/varanus-launcher.svg"

  # The lock screen: lock, screenshot, then unlock by typing the password (a first key shows
  # the password field).
  g "loginctl lock-sessions"
  if wait_for 20 look_is_locked; then
    sleep 5; shot "$n-lock"; magick "$W/$n-lock.ppm" "$W/$n-lock.png" 2>/dev/null
    keys shift; sleep 2; typetext "$USERPW"; keys ret
    wait_for 30 look_is_unlocked && ok "$n: the session locks and unlocks with the password" \
      || { bad "$n: the session is still locked after typing the password"; shot "$n-lock-stuck"; g "loginctl unlock-sessions"; }
  else
    bad "$n: loginctl lock-sessions didn't lock the session"
  fi

  # System Settings > About this System.
  g "systemd-run --user -M $USERNAME@ -q --unit=test-look-about -- systemsettings kcm_about-distro" </dev/null >/dev/null 2>&1
  sleep 12; shot "$n-about"; magick "$W/$n-about.ppm" "$W/$n-about.png" 2>/dev/null
  g "systemctl --user -M $USERNAME@ stop test-look-about" </dev/null >/dev/null 2>&1
  look_spinner "$n"
  echo "  CHECK the screenshots $W/$n-plasma.ppm, $n-lock.png and $n-about.png: wallpaper, lock screen, About logo"
}

# Brave's windows in the user's session, one "class | caption" line each, from a KWin script.
look_brave_windows() {
  local tag=varanus-brave-$RANDOM$RANDOM
  g "cat > /var/tmp/$tag.js; chmod 644 /var/tmp/$tag.js" <<EOF
for (const w of workspace.windowList())
    if (/brave/i.test(w.resourceClass) || /brave/i.test(w.desktopFileName))
        print("$tag " + w.resourceClass + " | " + w.caption);
EOF
  look_kwin_script "$tag" "/var/tmp/$tag.js" >/dev/null 2>&1; sleep 1
  as_user busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$tag" >/dev/null 2>&1
  g "journalctl -b --no-pager -o cat --since=-120s; rm -f /var/tmp/$tag.js" | sed -n "s/^\(js: \)\{0,1\}$tag //p"
}
# look_brave_has <pattern>: a Brave window whose line matches; the lines stay in $brave_wins.
look_brave_has() { brave_wins=$(look_brave_windows); grep -q -- "$1" <<<"$brave_wins"; }
look_brave_running() { g "pgrep -u $USERNAME -f '^/opt/brave.com/brave/brave'" >/dev/null 2>&1; }
# Close every Brave window as its title bar's X does, and wait up to 20 s for Brave to end. With
# more than one tab Brave asks "Close all tabs?" first and keeps running.
look_brave_close() {
  local tag=varanus-brave-close-$RANDOM$RANDOM _
  g "cat > /var/tmp/$tag.js; chmod 644 /var/tmp/$tag.js" <<'EOF'
for (const w of workspace.windowList())
    if (/brave/i.test(w.resourceClass) || /brave/i.test(w.desktopFileName)) w.closeWindow();
EOF
  look_kwin_script "$tag" "/var/tmp/$tag.js" >/dev/null 2>&1
  as_user busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$tag" >/dev/null 2>&1
  g "rm -f /var/tmp/$tag.js"
  for _ in $(seq 20); do look_brave_running || return 0; sleep 1; done; return 1
}
# Between checks: end Brave (closed, else SIGTERM to its main process, which Brave takes as a
# clean exit) and drop its saved session. Brave reopens the last session's tabs by default
# (seen 2026-12-17), so each check then starts with one window of one tab.
look_brave_stop() {
  local _
  if ! look_brave_close; then
    g "pkill -TERM -o -u $USERNAME -f '^/opt/brave.com/brave/brave'"
    for _ in $(seq 20); do look_brave_running || break; sleep 1; done
  fi
  look_brave_running && bad "$n: Brave still runs after SIGTERM"
  g "rm -rf /home/$USERNAME/.config/BraveSoftware/Brave-Browser/Default/Sessions"
}
# Brave's profile lock, ~/.config/BraveSoftware/Brave-Browser/SingletonLock: "<host>-<pid>".
look_brave_lock() { g "readlink /home/$USERNAME/.config/BraveSoftware/Brave-Browser/SingletonLock" 2>/dev/null; }
# How Brave's last run ended, from its profile: Normal, or Crashed (or still running).
look_brave_exit() {
  g "sed -n 's/.*\"exit_type\":\"\([A-Za-z]*\)\".*/\1/p' /home/$USERNAME/.config/BraveSoftware/Brave-Browser/Default/Preferences"
}
# Apps with a window in the task bar that aren't pinned: the dock shows them after its pins,
# so it grows around the center (the varanus-firstboot window at the first logins, 2026-12-22).
# $1: the pinned desktop files. Prints how many.
look_dock_extra() {
  local tag=varanus-dock-$RANDOM$RANDOM
  g "cat > /var/tmp/$tag.js; chmod 644 /var/tmp/$tag.js" <<EOF
for (const w of workspace.windowList())
    if (w.normalWindow && !w.skipTaskbar) print("$tag " + w.desktopFileName);
EOF
  look_kwin_script "$tag" "/var/tmp/$tag.js" >/dev/null 2>&1; sleep 1
  as_user busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$tag" >/dev/null 2>&1
  g "journalctl -b --no-pager -o cat --since=-60s; rm -f /var/tmp/$tag.js" | sed -n "s/^\(js: \)\{0,1\}$tag //p" |
    sort -u | while read -r d; do [[ " $1 " == *" $d.desktop "* ]] || echo "$d"; done | wc -l
}
# Click the dock's first icon and wait for a Brave window. The icons are 62 px apart around the
# screen's center, about 37 px above the bottom edge (measured 2026-12-17 at 1280x800), one per
# pin and per running app that isn't pinned. Push at the bottom edge first, in case the dock is
# hidden. Uses look_brave's locals.
look_brave_dock() {
  local extra; extra=$(look_dock_extra "$pins")
  dx=$((sw / 2 - ($(wc -w <<<"$pins") + extra - 1) * 31))
  [ "$extra" = 0 ] || echo "    dock: $extra running app(s) besides the pins; first icon at x=$dx"
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" "$dx" $((sh - 100)) "$dx" $((sh - 1)) 0.3
  python3 -I "$py" pointer "$W/qmp.sock" "$sw" "$sh" "$dx" $((sh - 1)) $((dx + 60)) $((sh - 1)) 1
  sleep 1; python3 -I "$py" click "$W/qmp.sock" "$sw" "$sh" "$dx" "$dy"
  wait_for 60 look_brave_has .
}

# look_brave <name> <dock pins> <screen width> <height>: openspec add-brave task 4.2 (links open
# in Brave; Brave from the dock opens, closes, opens again, and again after a new login).
look_brave() {
  local n=$1 pins=$2 sw=$3 sh=$4 py=tests/installer/look_vm.py url=https://example.org
  local brave_wins host lock dx dy=$((sh - 37)) out
  host=$(g hostname)
  echo "    Brave: host name $host; profile lock at the start: $(look_brave_lock || echo none)"
  [[ $pins == brave-browser.desktop\ * ]] && ok "$n: Brave is first in the dock" || bad "$n: dock pins: $pins"
  if look_brave_has .; then
    echo "    Brave windows at the start (restored by the session): $(tr '\n' ';' <<<"$brave_wins")"
    grep -qi 'in use' <<<"$brave_wins" && bad "$n: Brave says its profile is in use: $brave_wins"
  fi
  look_brave_stop

  # KDE's opener (xdg-open) and GLib's (gio open, as GTK apps do). gio starts Brave as its own
  # child, so its unit stays (-r) and Brave isn't stopped with it.
  as_user xdg-open "$url" >/dev/null 2>&1
  wait_for 60 look_brave_has 'Example Domain' && ok "$n: xdg-open $url opens a Brave window" \
    || bad "$n: xdg-open $url: Brave windows: ${brave_wins:-none}"
  shot "$n-brave-xdg-open"
  look_brave_stop
  g "systemctl --user -M $USERNAME@ stop test-brave-gio; systemctl --user -M $USERNAME@ reset-failed test-brave-gio
     systemd-run --user -M $USERNAME@ -q -r --unit=test-brave-gio -- gio open $url" </dev/null >/dev/null 2>&1
  wait_for 60 look_brave_has 'Example Domain' && ok "$n: gio open $url opens a Brave window" \
    || bad "$n: gio open $url: Brave windows: ${brave_wins:-none}"
  look_brave_stop
  g "systemctl --user -M $USERNAME@ stop test-brave-gio" </dev/null >/dev/null 2>&1

  # The dock, with Brave not running: one window of one tab, so closing it ends Brave.
  look_brave_dock && ok "$n: Brave from the dock opens a window ($(head -1 <<<"$brave_wins"))" \
    || bad "$n: no Brave window after a click on the dock's first icon"
  shot "$n-brave-dock"
  look_brave_close && ok "$n: Brave ends when its window closes" \
    || { bad "$n: Brave still runs 20 s after its window closed"; look_brave_stop; }
  look_brave_dock && ok "$n: Brave from the dock opens a window again" \
    || bad "$n: no Brave window the second time from the dock"

  # Log out with Brave open, as people do, and in again: Brave ends cleanly (or it offers to
  # restore "pages" at its next start), and no "profile in use".
  echo "    Brave's profile lock before the logout: $(look_brave_lock || echo none)"
  as_user busctl --user --timeout=10 call org.kde.Shutdown /Shutdown org.kde.Shutdown logout >/dev/null 2>&1
  sleep 10
  if wait_for 120 greeter_up; then
    out=$(look_brave_exit)
    [ "$out" = Normal ] && ok "$n: Brave ended cleanly at the logout" \
      || bad "$n: Brave's exit at the logout: ${out:-unknown}; still running: $(look_brave_running && echo yes || echo no)"
    sleep 10; typetext "$USERPW"; sleep 1; keys ret
  fi
  if ! wait_for 180 plasma_up; then
    bad "$n: no Plasma session after logging out and in again"; shot "$n-relogin"; return
  fi
  sleep 20
  if look_brave_has .; then
    echo "    Brave windows after the new login (restored by the session): $(tr '\n' ';' <<<"$brave_wins")"
    grep -qi 'in use' <<<"$brave_wins" && bad "$n: Brave says its profile is in use: $brave_wins"
  fi
  look_brave_stop
  look_brave_dock && ! grep -qi 'in use' <<<"$brave_wins" \
    && ok "$n: after a new login Brave from the dock opens a window ($(head -1 <<<"$brave_wins"))" \
    || bad "$n: after a new login: Brave windows: ${brave_wins:-none}"
  lock=$(look_brave_lock)
  [[ $lock == "$host"-* ]] && g "kill -0 ${lock##*-}" 2>/dev/null \
    && ok "$n: Brave's profile lock names this host and a running Brave ($lock)" \
    || bad "$n: Brave's profile lock: ${lock:-none} (host $host)"
  out=$(g "journalctl -b --no-pager -o cat _UID=\$(id -u $USERNAME)" | grep -i 'profile.*in use\|in use by another' | head -3)
  [ -z "$out" ] && ok "$n: no \"profile in use\" in the user's journal" || bad "$n: $out"
  shot "$n-brave-relogin"
  echo "  CHECK the screenshots $W/$n-brave-xdg-open.ppm, $n-brave-dock.ppm and $n-brave-relogin.ppm: Brave windows"
  look_brave_stop
}
