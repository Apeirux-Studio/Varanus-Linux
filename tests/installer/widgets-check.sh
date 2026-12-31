# shellcheck shell=bash
# SPDX-License-Identifier: MIT
# Window Buttons and Window Title in a logged-in Plasma session (openspec add-window-applets,
# task 3.2; spec desktop-kde-widgets). Sourced by tests/installer/agama-vm-test.sh, which
# provides g, as_user, ok, bad, shot, W and USERNAME.
# widgets_check <name>: $1 names the boot in messages and screenshots. The default panels hold
# neither widget (design.md D5). Then, with Kate open, a new panel gets both widgets through
# plasmashell's evaluateScript; no QML message in this boot's journal names either widget; the
# screenshot $W/<name>-widgets.ppm shows them; the panel is removed again.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here

widgets_check() {
  local n=$1 out since id
  # A system from before varanus-desktop-kde 0.7.0 has neither widget: nothing to check.
  g "rpm -q --requires varanus-desktop-kde | grep -q plasma6-window-title-applet" </dev/null >/dev/null 2>&1 \
    || { echo "  NOTE $n: varanus-desktop-kde doesn't require the window widgets, no widget check"; return; }
  out=$(g "cat /home/$USERNAME/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>&1)
  grep -qE '^plugin=org\.kde\.window(buttons|title)$' <<<"$out" \
    && bad "$n: a default panel holds Window Buttons or Window Title" \
    || ok "$n: the default panels hold neither Window Buttons nor Window Title"

  # One script for both steps, so the JavaScript needs no quoting through ssh and systemd-run.
  # print() lines are what evaluateScript returns.
  g 'cat > /var/tmp/varanus-widgets.sh; chmod 755 /var/tmp/varanus-widgets.sh' <<'EOF'
#!/bin/sh
case $1 in
add) js='var p = new Panel; p.location = "top";
p.addWidget("org.kde.windowbuttons"); p.addWidget("org.kde.windowtitle");
print(p.id + " " + p.location + " " + p.widgets().map(function (w) { return w.type; }).join(","));' ;;
remove) js="panelById($2).remove(); print(\"removed\");" ;;
*) exit 2 ;;
esac
exec busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$js"
EOF
  # Kate is the active window the two widgets follow.
  g "systemd-run --user -M $USERNAME@ -q --unit=test-widgets-kate -- kate" </dev/null >/dev/null 2>&1
  sleep 15
  since=$(g "date +%s")
  out=$(as_user /var/tmp/varanus-widgets.sh add 2>&1)
  echo "    evaluateScript: $out"
  id=$(sed -nE 's/^s "([0-9]+) .*/\1/p' <<<"$out")
  [[ $out == *" org.kde.windowbuttons,org.kde.windowtitle"* ]] \
    && ok "$n: a new panel takes Window Buttons and Window Title" \
    || bad "$n: adding the widgets to a new panel: $out"
  sleep 15; shot "$n-widgets"
  echo "  CHECK the screenshot $W/$n-widgets.ppm: Kate's buttons in Klassy's style and Kate's title in the new panel"
  g "journalctl -b -q --no-pager --since @$since" > "$W/$n-widgets-journal.log" 2>&1
  all=$(grep -E 'org\.kde\.(windowbuttons|windowtitle)|org/kde/appletdecoration' "$W/$n-widgets-journal.log" |
    grep -iE '\.qml|error|warning|not installed|not a type')
  # Qt's deprecation warnings (Window Buttons 0.14.0's old-style Connections handlers,
  # main.qml:220 and :225, 2026-12-31) still work: list them, fail on anything else.
  dep=$(grep -E ' are deprecated\. ' <<<"$all")
  out=$(grep -vE ' are deprecated\. ' <<<"$all")
  [ -n "$dep" ] && echo "    note: $(wc -l <<<"$dep") QML deprecation warning(s): $(head -2 <<<"$dep" | sed 's/.*plasmoids\///' | tr '\n' ';')"
  [ -z "$out" ] && ok "$n: no QML error in the journal names either widget" \
    || bad "$n: QML messages for the widgets: $(head -5 <<<"$out" | tr '\n' ';')"
  if [ -n "$id" ]; then
    out=$(as_user /var/tmp/varanus-widgets.sh remove "$id" 2>&1)
    [[ $out == 's "removed'* ]] && ok "$n: the test panel is removed" || bad "$n: removing the test panel: $out"
  fi
  g "systemctl --user -M $USERNAME@ stop test-widgets-kate; rm -f /var/tmp/varanus-widgets.sh" </dev/null >/dev/null 2>&1
}
