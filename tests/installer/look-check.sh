# shellcheck shell=bash
# SPDX-License-Identifier: MIT
# The desktop look in a logged-in Plasma session (openspec add-kde-look, task 5.1). Sourced by
# tests/installer/agama-vm-test.sh, which provides g, as_user, ok, bad, shot, mon, W, USERNAME,
# a QMP socket at $W/qmp.sock, a USB controller with id xhci, and the screenshot $W/<name>-plasma.ppm
# taken after the login with no app open.
# look_check <name>: $1 names the boot in messages and screenshots.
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
  panels=$(g "cat /home/$USERNAME/.config/plasma-org.kde.plasma.desktop-appletsrc" | python3 -I "$py" panels)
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
}
