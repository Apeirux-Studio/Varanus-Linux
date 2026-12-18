#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Full-screen GTK3 window with black text on white, for counting colored edge pixels
(tests/fonts/fringe-count.py) in what a GTK3 app renders (openspec add-fonts task 4.2).

Run it as the session's user with GDK_BACKEND=x11 for XWayland, or wayland for native.
Needs python3-gobject-Gdk and typelib-1_0-Gtk-3_0 (Lutris brings both on Varanus).
"""
import gi

gi.require_version("Gtk", "3.0")
from gi.repository import Gtk  # noqa: E402

CSS = b"window, label { background-color: #ffffff; color: #000000; }"

provider = Gtk.CssProvider()
provider.load_from_data(CSS)
win = Gtk.Window(title="varanus-font-test")
Gtk.StyleContext.add_provider_for_screen(
    win.get_screen(), provider, Gtk.STYLE_PROVIDER_PRIORITY_USER)
label = Gtk.Label()
label.set_markup(
    "<span size='xx-large'>Latin text: The quick brown fox jumps over the lazy dog.\n"
    "Ελληνικά Русский 日本語 简体中文 한국어 العربية हिन्दी ภาษาไทย</span>\n"
    "Small text 10 pt: 0123456789 abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ")
win.add(label)
win.connect("destroy", Gtk.main_quit)
win.fullscreen()
win.show_all()
Gtk.main()
