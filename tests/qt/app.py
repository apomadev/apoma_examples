#!/usr/bin/env python3
"""The qt test's app: a red Qt 6 window with a text field. It says on stdout what reaches it
(READY, CLICK, KEY, TEXT, PASTE) and does what its stdin says (focus, clear, copy, paste,
popup, dialog)."""
import os
import sys


def say(*a):
    print(*a, flush=True)


try:
    from PyQt6.QtCore import QEvent, QPoint, QSocketNotifier, Qt, QTimer
    from PyQt6.QtGui import QGuiApplication, QKeySequence
    from PyQt6.QtWidgets import QApplication, QLabel, QLineEdit, QMenu, QVBoxLayout, QWidget
except ImportError as e:
    say("MISSING Qt 6 for Python (Debian: python3-pyqt6 qt6-wayland; Arch: python-pyqt6 qt6-wayland):", e)
    sys.exit(0)

BUTTONS = {Qt.MouseButton.LeftButton: 1, Qt.MouseButton.MiddleButton: 2, Qt.MouseButton.RightButton: 3}


class Window(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("apoma qt test")
        self.setStyleSheet("QWidget { background: #ff0000; } QLineEdit { background: #ffffff; color: #000000; }")
        self.resize(512, 384)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        self.entry = QLineEdit()
        self.entry.textChanged.connect(lambda t: say("TEXT", t))
        layout.addWidget(self.entry)
        layout.addStretch()
        self.pending = b""
        self.notifier = QSocketNotifier(0, QSocketNotifier.Type.Read)
        self.notifier.activated.connect(self.command)

    def mousePressEvent(self, e):
        p = e.position()
        say("CLICK", BUTTONS.get(e.button(), 0), round(p.x()), round(p.y()), e.pointingDevice().type().name.lower())

    def command(self):
        data = os.read(0, 65536)
        if not data:
            QApplication.quit()
            return
        self.pending += data
        while b"\n" in self.pending:
            line, self.pending = self.pending.split(b"\n", 1)
            self.do(line.decode())

    def do(self, line):
        what, _, rest = line.partition(" ")
        clipboard = QGuiApplication.clipboard()
        if what == "focus":
            self.entry.setFocus()
        elif what == "clear":
            self.entry.clear()
        elif what == "copy":
            clipboard.setText(rest)
        elif what == "paste":
            say("PASTE", clipboard.text())
        elif what == "popup":
            m = QMenu(self)
            m.addAction("a popup")
            m.popup(self.mapToGlobal(QPoint(50, 50)))
        elif what == "dialog":
            self.second = QLabel("a second window")
            self.second.setWindowTitle("apoma qt second")
            self.second.resize(200, 120)
            self.second.show()


class Keys(QWidget):
    """Every key press the app gets, once: where it lands (the focused widget, else the window)."""

    def eventFilter(self, obj, e):
        if e.type() == QEvent.Type.KeyPress and obj is (QApplication.focusWidget() or w):
            say("KEY", QKeySequence(e.key()).toString().lower())
        return False


app = QApplication(sys.argv)
QGuiApplication.setDesktopFileName("dev.apoma.test.qt")
w = Window()
keys = Keys()
app.installEventFilter(keys)
w.show()
QTimer.singleShot(800, lambda: say("READY"))
app.exec()
