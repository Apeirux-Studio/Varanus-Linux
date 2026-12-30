#!/usr/bin/python3 -I
# SPDX-License-Identifier: MIT
"""Reads and drives the varanus-firstboot window through AT-SPI, for
tests/varanus-firstboot/vm-test.sh (add-first-boot-helper task 4.1). Runs in the guest as the
logged-in user (systemd-run --user), with python3-atspi installed and the window started
with QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1 (Qt registers on the accessibility bus only when
asked to).

  a11y.py tree            every object of the window: "role | name | states | text"
  a11y.py texts [GROUP]   the names of the labels and buttons that are showing, one per line,
                          "log: <line>" for each line of the log pane and "text: <line>" for
                          each line of another text field (NVIDIA's license); with GROUP, only
                          those in the showing group box titled GROUP ("Time zone")
  a11y.py press NAME      press the showing push button named NAME
  a11y.py toggle NAME     toggle the showing check box named NAME
  a11y.py checked NAME    exit 0 when the check box NAME is checked, 1 when not
  a11y.py value GROUP     the text the first showing combo box in the group box titled GROUP
                          shows (Qt names a combo box after its current text, so it is found
                          by its group box)
  a11y.py type GROUP TEXT put TEXT in the edit field of that combo box, as typing it would
                          (add-timezone-offer task 4.1)
Exit 3: no varanus-firstboot window on the accessibility bus; 4: no such widget.
"""
import sys

import gi

gi.require_version("Atspi", "2.0")
from gi.repository import Atspi  # noqa: E402

APP = "varanus-firstboot"
TITLE = "Varanus Setup"
LOG = "Log"
S = Atspi.StateType
# Role names differ between at-spi2-core versions ("push button" became "button").
BUTTON = ("push button", "button")
CHECK = ("check box",)
COMBO = ("combo box",)
# Qt gives a QGroupBox the Grouping role, which at-spi2 calls "panel" (older: "grouping").
GROUP = ("panel", "grouping")


def window():
    desktop = Atspi.get_desktop(0)
    for i in range(desktop.get_child_count()):
        app = desktop.get_child_at_index(i)
        if app is None or app.get_name() != APP:
            continue
        for j in range(app.get_child_count()):
            w = app.get_child_at_index(j)
            if w is not None and w.get_name() == TITLE:
                return w
    return None


def walk(obj, depth=0):
    yield obj, depth
    for i in range(obj.get_child_count()):
        c = obj.get_child_at_index(i)
        if c is not None:
            yield from walk(c, depth + 1)


def states(obj):
    st = obj.get_state_set()
    return [n for n, t in (("showing", S.SHOWING), ("enabled", S.ENABLED),
                           ("checked", S.CHECKED), ("focused", S.FOCUSED)) if st.contains(t)]


def text(obj):
    if obj.get_text_iface() is None:
        return ""
    return Atspi.Text.get_text(obj, 0, Atspi.Text.get_character_count(obj))


def find(root, roles, name):
    for obj, _ in walk(root):
        if obj.get_role_name() in roles and obj.get_name() == name and "showing" in states(obj):
            return obj
    return None


def combo_edit(combo):
    """The edit field of an editable combo box: its child with an editable text."""
    for obj, _ in walk(combo):
        if obj is not combo and obj.get_editable_text_iface() is not None:
            return obj
    return None


def combo_value(combo):
    edit = combo_edit(combo)
    if edit is not None:
        return text(edit)
    return text(combo) or combo.get_name()


def act(obj):
    a = obj.get_action_iface()
    if a is None or a.get_n_actions() < 1:
        return False
    return a.do_action(0)


def main(argv):
    w = window()
    if w is None:
        print(f"no {APP} window", file=sys.stderr)
        return 3
    cmd = argv[1] if len(argv) > 1 else "tree"
    if cmd == "tree":
        for obj, d in walk(w):
            body = text(obj).replace("\n", "\\n")[:300]
            print(f"{'  ' * d}{obj.get_role_name()} | {obj.get_name()} | "
                  f"{','.join(states(obj))} | {body}")
        return 0
    if cmd == "texts" and len(argv) in (2, 3):
        root = w
        if len(argv) == 3:
            root = find(w, GROUP, argv[2])
            if root is None:
                print(f"no showing group box named {argv[2]!r}", file=sys.stderr)
                return 4
        for obj, _ in walk(root):
            if "showing" not in states(obj):
                continue
            role = obj.get_role_name()
            if (role == "label" or role in BUTTON + CHECK) and obj.get_name():
                print(obj.get_name())
            elif role == "text" and text(obj):
                # Qt names a text field after its group box: the log pane's is "Log".
                prefix = "log" if obj.get_name() == LOG else "text"
                for line in text(obj).splitlines():
                    print(f"{prefix}: {line}")
        return 0
    if cmd in ("press", "toggle", "checked") and len(argv) == 3:
        roles = BUTTON if cmd == "press" else CHECK
        obj = find(w, roles, argv[2])
        if obj is None:
            print(f"no showing {roles[0]} named {argv[2]!r}", file=sys.stderr)
            return 4
        if cmd == "checked":
            return 0 if "checked" in states(obj) else 1
        if "enabled" not in states(obj):
            print(f"{argv[2]!r} is disabled", file=sys.stderr)
            return 4
        return 0 if act(obj) else 5
    if cmd in ("value", "type") and len(argv) == (3 if cmd == "value" else 4):
        group = find(w, GROUP, argv[2])
        obj = next((o for o, _ in walk(group) if o.get_role_name() in COMBO
                    and "showing" in states(o)), None) if group is not None else None
        if obj is None:
            print(f"no showing combo box in a group box titled {argv[2]!r}", file=sys.stderr)
            return 4
        if cmd == "value":
            print(combo_value(obj))
            return 0
        edit = combo_edit(obj)
        if edit is None:
            print(f"{argv[2]!r} has no edit field", file=sys.stderr)
            return 4
        return 0 if Atspi.EditableText.set_text_contents(edit, argv[3]) else 5
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
