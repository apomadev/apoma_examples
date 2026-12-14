#!/usr/bin/env python3
"""The gtk test's app: a red GTK 4 window with a text field. It says on stdout what reaches it
(READY, CLICK, KEY, TEXT, PASTE) and does what its stdin says (focus, clear, copy, paste,
popup, dialog)."""
import os
import sys


def say(*a):
    print(*a, flush=True)


try:
    import gi
    gi.require_version("Gtk", "4.0")
    gi.require_version("Gdk", "4.0")
    from gi.repository import Gdk, GLib, GObject, Gtk
except (ImportError, ValueError) as e:
    say("MISSING GTK 4 for Python (Debian: python3-gi gir1.2-gtk-4.0):", e)
    sys.exit(0)

CSS = "window { background: #ff0000; } entry { background: #ffffff; color: #000000; }"


# Wayland's app_id is the program's name: python3 otherwise
GLib.set_prgname("dev.apoma.test.gtk")


class App(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="dev.apoma.test.gtk")
        self.pending = b""

    def do_activate(self):
        css = Gtk.CssProvider()
        try:
            css.load_from_data(CSS.encode(), -1)
        except TypeError:  # Debian 12's older PyGObject: without the length
            css.load_from_data(CSS.encode())
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER)
        w = self.window = Gtk.ApplicationWindow(application=self, title="apoma gtk test")
        w.set_default_size(512, 384)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.entry = Gtk.Entry()
        self.entry.connect("changed", lambda e: say("TEXT", e.get_text()))
        box.append(self.entry)
        w.set_child(box)
        click = Gtk.GestureClick(button=0)
        click.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        click.connect("pressed", self.pressed)
        w.add_controller(click)
        keys = Gtk.EventControllerKey()
        keys.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        keys.connect("key-pressed", lambda c, kv, code, state: say("KEY", Gdk.keyval_name(kv)) or False)
        w.add_controller(keys)
        GLib.io_add_watch(GLib.IOChannel.unix_new(0), GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN | GLib.IOCondition.HUP, self.command)
        w.connect("map", lambda _: GLib.timeout_add(500, lambda: say("READY") or False))
        w.present()

    def pressed(self, gesture, n, x, y):
        device = gesture.get_current_event_device()
        source = device.get_source().value_nick if device else "none"
        say("CLICK", gesture.get_current_button(), round(x), round(y), source)

    def command(self, channel, condition):
        data = os.read(0, 65536) if condition & GLib.IOCondition.IN else b""
        if not data:
            self.quit()
            return False
        self.pending += data
        while b"\n" in self.pending:
            line, self.pending = self.pending.split(b"\n", 1)
            self.do(line.decode())
        return True

    def do(self, line):
        what, _, rest = line.partition(" ")
        clipboard = Gdk.Display.get_default().get_clipboard()
        if what == "focus":
            self.entry.grab_focus()
        elif what == "clear":
            self.entry.set_text("")
        elif what == "copy":
            clipboard.set_content(Gdk.ContentProvider.new_for_value(GObject.Value(str, rest)))
        elif what == "paste":
            clipboard.read_text_async(None, lambda c, r: say("PASTE", c.read_text_finish(r)))
        elif what == "popup":
            p = Gtk.Popover()
            p.set_child(Gtk.Label(label="a popup"))
            p.set_parent(self.entry)
            p.popup()
        elif what == "dialog":
            d = Gtk.Window(title="apoma gtk second", transient_for=self.window)
            d.set_default_size(200, 120)
            d.present()


App().run([])
