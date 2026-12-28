"""
bubble.py - the pet's dialogue box (backend for bubble.qml)

A small speech bubble that appears above the pet. Messages go into a queue and
are shown one at a time; each stays until you press "Got it".

Right now it is used for reminders. The Gemini answer will use the same box:
    bubble.say("answer", "Answer", the_text)

Used by main.py.
"""

from datetime import datetime

from PySide6.QtCore import Property, QObject, Signal, Slot

MAX_TEXT = 1000     # longer text is cut (the bubble scrolls, but keep it sane)
MAX_QUEUE = 50      # never let an endless stream of messages pile up


class BubbleController(QObject):
    currentChanged = Signal()
    queuedChanged = Signal()
    shownChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        self._queue: list[dict] = []      # _queue[0] is the message on screen
        self._suppressed = False          # true while the pet hides for a screenshot

    # ---- what QML reads ------------------------------------------------------
    def _current(self, key: str) -> str:
        return self._queue[0][key] if self._queue else ""

    @Property(bool, notify=shownChanged)
    def shown(self):
        return bool(self._queue) and not self._suppressed

    @Property(str, notify=currentChanged)
    def kind(self):
        return self._current("kind")

    @Property(str, notify=currentChanged)
    def title(self):
        return self._current("title")

    @Property(str, notify=currentChanged)
    def meta(self):
        return self._current("meta")

    @Property(str, notify=currentChanged)
    def text(self):
        return self._current("text")

    @Property(int, notify=queuedChanged)
    def queued(self):
        """How many more messages are waiting behind the one on screen."""
        return max(0, len(self._queue) - 1)

    # ---- adding messages ---------------------------------------------------------
    @Slot(str, str, str, str)
    def say(self, kind: str, title: str, text: str, meta: str = "") -> None:
        """Queue a message. kind is "reminder" or "answer"."""
        text = (text or "").strip()
        if not text or len(self._queue) >= MAX_QUEUE:
            return
        if len(text) > MAX_TEXT:
            text = text[:MAX_TEXT].rstrip() + "\u2026"
        was_shown = self.shown
        was_empty = not self._queue
        self._queue.append({"kind": kind, "title": title, "meta": meta, "text": text})
        if was_empty:
            self.currentChanged.emit()
        self.queuedChanged.emit()
        if self.shown != was_shown:
            self.shownChanged.emit()

    @Slot(str, int, int)
    def showReminder(self, text: str, hour: int, minute: int) -> None:
        self.say("reminder", "Reminder", text, f"{hour:02d}:{minute:02d}")

    @Slot()
    def showTest(self) -> None:
        """Preview button in the Pet tab."""
        self.say("reminder", "Reminder", "This is how your reminders will look.",
                 datetime.now().strftime("%H:%M"))

    # ---- closing ------------------------------------------------------------------
    @Slot()
    def dismiss(self) -> None:
        """"Got it": close the message on screen and show the next one, if any."""
        if not self._queue:
            return
        was_shown = self.shown
        del self._queue[0]
        self.currentChanged.emit()
        self.queuedChanged.emit()
        if self.shown != was_shown:
            self.shownChanged.emit()

    # ---- screenshots -------------------------------------------------------------------
    def setSuppressed(self, value: bool) -> None:
        """Hide the bubble while a screenshot is being taken (it must not be in the picture)."""
        if value != self._suppressed:
            was_shown = self.shown
            self._suppressed = value
            if self.shown != was_shown:
                self.shownChanged.emit()
