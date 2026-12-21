import sys
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QObject, QTimer, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle


class Backend(QObject):
    def __init__(self):
        super().__init__()
        self.reminders = []                      # same order as the QML list

        self.timer = QTimer(self)
        self.timer.timeout.connect(self.check)
        self.timer.start(1000)                   # check every second

    @Slot(str, int, int)
    def addReminder(self, text, hour, minute):
        self.reminders.append(
            {"text": text, "hour": hour, "minute": minute, "last_fired": None}
        )
        print(f"Added: '{text}' at {hour:02d}:{minute:02d}", flush=True)

    @Slot(int)
    def removeReminder(self, index):
        if 0 <= index < len(self.reminders):
            del self.reminders[index]

    def check(self):
        now = datetime.now()
        today = now.date()
        for r in self.reminders:
            if (r["hour"] == now.hour
                    and r["minute"] == now.minute
                    and r["last_fired"] != today):
                r["last_fired"] = today          # fire only once per day
                print(f"[REMINDER {now:%H:%M}] {r['text']}", flush=True)


app = QGuiApplication(sys.argv)
QQuickStyle.setStyle("Basic")

backend = Backend()
engine = QQmlApplicationEngine()
engine.rootContext().setContextProperty("backend", backend)   # before load()
engine.load(str(Path(__file__).parent / "main.qml"))

if not engine.rootObjects():
    sys.exit(-1)
sys.exit(app.exec())
