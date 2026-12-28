"""
reminder.py - reminders (backend for the Reminders tab, reminder.qml)

Same behaviour as before: add a reminder (text + time of day) and, while the
app is running, its text is printed to the terminal at that time, once a day.
Used by main.py.
"""

from datetime import datetime

from PySide6.QtCore import QObject, QTimer, Signal, Slot


class ReminderBackend(QObject):
    fired = Signal(str, int, int)   # text, hour, minute: a reminder is due (main.py shows it in the pet's dialogue box)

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
                self.fired.emit(r["text"], r["hour"], r["minute"])
