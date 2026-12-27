"""
prompt.py - "prompt for the next capture" window (PySide6 + QML)

Pick small prompts (Explain, Concise, Elaborate, ...) that will be sent along
with the screenshot. This file is UI + state only: the actual sending to Gemini
comes later.

Files (all next to this one):
    prompt.py
    prompt.qml
    prompt_settings.json   <- created automatically (chips, selection, note)

Run it on its own:     python prompt.py
Use it in your pet:    from prompt import get_active_prompt
                       text = get_active_prompt()      # "" if nothing chosen
"""

import json
import sys
import uuid
from pathlib import Path

from PySide6.QtCore import Property, QObject, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

BASE_DIR = Path(__file__).resolve().parent
SETTINGS_FILE = BASE_DIR / "prompt_settings.json"
QML_FILE = BASE_DIR / "prompt.qml"

MAX_NOTE = 300
MAX_PRESETS = 30

# label = what the chip shows, text = what is actually sent with the image
DEFAULT_PRESETS = [
    {"id": "explain",   "label": "Explain",      "text": "Explain this clearly."},
    {"id": "concise",   "label": "Concise",      "text": "Keep the answer short."},
    {"id": "elaborate", "label": "Elaborate",    "text": "Go into more detail."},
    {"id": "steps",     "label": "Step by step", "text": "Walk through it step by step."},
    {"id": "solve",     "label": "Solve",        "text": "Solve this and show the answer."},
    {"id": "summarize", "label": "Summarize",    "text": "Summarize this."},
    {"id": "simple",    "label": "Simple words", "text": "Explain it in simple words."},
    {"id": "translate", "label": "Translate",    "text": "Translate this to English."},
    {"id": "answer",    "label": "Answer only",  "text": "Give only the final answer."},
]


# --------------------------------------------------------------------------
# pure helpers
# --------------------------------------------------------------------------
def compose(presets: list[dict], selected: list[str], note: str) -> str:
    """Selected chips (in chip order) + the free note, joined into one message."""
    chosen = set(selected)
    parts = [p["text"] for p in presets if p["id"] in chosen]
    note = (note or "").strip()
    if note:
        parts.append(note)
    return " ".join(parts)


def _clean_presets(raw) -> list[dict] | None:
    if not isinstance(raw, list):
        return None
    out, seen = [], set()
    for item in raw:
        if not isinstance(item, dict):
            continue
        pid, label, text = item.get("id"), item.get("label"), item.get("text")
        if all(isinstance(v, str) and v.strip() for v in (pid, label, text)) and pid not in seen:
            seen.add(pid)
            out.append({"id": pid, "label": label.strip(), "text": text.strip()})
    return out


def _load() -> dict:
    state = {
        "presets": [dict(p) for p in DEFAULT_PRESETS],
        "selected": [],
        "note": "",
        "keep": False,
    }
    try:
        data = json.loads(SETTINGS_FILE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return state
    if not isinstance(data, dict):
        return state

    presets = _clean_presets(data.get("presets"))
    if presets is not None:           # an empty list is allowed (user removed all)
        state["presets"] = presets
    ids = {p["id"] for p in state["presets"]}
    selected = data.get("selected")
    if isinstance(selected, list):
        state["selected"] = [s for s in selected if isinstance(s, str) and s in ids]
    note = data.get("note")
    if isinstance(note, str):
        state["note"] = note[:MAX_NOTE]
    state["keep"] = data.get("keep") is True
    return state


def get_active_prompt() -> str:
    """The text to send with the next screenshot ("" when nothing is chosen)."""
    s = _load()
    return compose(s["presets"], s["selected"], s["note"])


def keep_for_every_capture() -> bool:
    """True if the user wants the prompt reused on every capture, not just the next."""
    return _load()["keep"]


# --------------------------------------------------------------------------
# backend exposed to QML as `backend`
# --------------------------------------------------------------------------
class PromptBackend(QObject):
    presetsChanged = Signal()
    selectedIdsChanged = Signal()
    noteChanged = Signal()
    keepChanged = Signal()
    previewChanged = Signal()
    message = Signal(str)

    def __init__(self) -> None:
        super().__init__()
        s = _load()
        self._presets: list[dict] = s["presets"]
        self._selected: list[str] = s["selected"]
        self._note: str = s["note"]
        self._keep: bool = s["keep"]

    # ---- properties ------------------------------------------------------
    @Property("QVariantList", notify=presetsChanged)
    def presets(self):
        return self._presets

    @Property("QVariantList", notify=selectedIdsChanged)
    def selectedIds(self):
        return self._selected

    @Property(str, notify=noteChanged)
    def note(self):
        return self._note

    @Property(bool, notify=keepChanged)
    def keep(self):
        return self._keep

    @Property(str, notify=previewChanged)
    def preview(self):
        return compose(self._presets, self._selected, self._note)

    # ---- internal --------------------------------------------------------
    def _save(self) -> None:
        try:
            SETTINGS_FILE.write_text(
                json.dumps(
                    {
                        "presets": self._presets,
                        "selected": self._selected,
                        "note": self._note,
                        "keep": self._keep,
                    },
                    indent=2,
                    ensure_ascii=False,
                ),
                encoding="utf-8",
            )
        except OSError as exc:
            print(f"[prompt] could not save settings: {exc}", file=sys.stderr)

    # ---- slots called from QML ------------------------------------------
    @Slot(str)
    def toggle(self, preset_id: str) -> None:
        if preset_id not in {p["id"] for p in self._presets}:
            return
        if preset_id in self._selected:
            self._selected = [s for s in self._selected if s != preset_id]
        else:
            self._selected = self._selected + [preset_id]
        self.selectedIdsChanged.emit()
        self.previewChanged.emit()
        self._save()

    @Slot(str)
    def setNote(self, text: str) -> None:
        text = text[:MAX_NOTE]
        if text != self._note:
            self._note = text
            self.noteChanged.emit()
            self.previewChanged.emit()
            self._save()

    @Slot()
    def saveNoteAsChip(self) -> None:
        text = self._note.strip()
        if not text:
            self.message.emit("Write a prompt first, then save it")
            return
        if len(self._presets) >= MAX_PRESETS:
            self.message.emit("You've reached the limit of saved prompts")
            return
        if any(p["text"].lower() == text.lower() or p["label"].lower() == text.lower()
               for p in self._presets):
            self.message.emit("That prompt is already saved")
            return

        new_id = "c_" + uuid.uuid4().hex[:8]
        self._presets = self._presets + [{"id": new_id, "label": text, "text": text}]
        self._selected = self._selected + [new_id]   # the new chip is selected,
        self._note = ""                              # and the note box is emptied
        self.presetsChanged.emit()
        self.selectedIdsChanged.emit()
        self.noteChanged.emit()
        self.previewChanged.emit()
        self._save()
        self.message.emit("Saved as a chip")

    @Slot(str)
    def removePreset(self, preset_id: str) -> None:
        self._presets = [p for p in self._presets if p["id"] != preset_id]
        self._selected = [s for s in self._selected if s != preset_id]
        self.presetsChanged.emit()
        self.selectedIdsChanged.emit()
        self.previewChanged.emit()
        self._save()

    @Slot()
    def restoreDefaults(self) -> None:
        have = {p["id"] for p in self._presets}
        customs = [p for p in self._presets if p["id"] not in {d["id"] for d in DEFAULT_PRESETS}]
        # defaults first (existing edits kept), then the user's own chips
        by_id = {p["id"]: p for p in self._presets}
        defaults = [by_id.get(d["id"], dict(d)) for d in DEFAULT_PRESETS]
        self._presets = defaults + customs
        self.presetsChanged.emit()
        self.previewChanged.emit()
        self._save()
        self.message.emit("Default prompts restored" if len(have) < len(self._presets)
                          else "All default prompts are already there")

    @Slot()
    def clearSelection(self) -> None:
        had = bool(self._selected) or bool(self._note)
        self._selected = []
        self._note = ""
        self.selectedIdsChanged.emit()
        self.noteChanged.emit()
        self.previewChanged.emit()
        self._save()
        if had:
            self.message.emit("Prompt cleared")

    @Slot(bool)
    def setKeep(self, value: bool) -> None:
        if value != self._keep:
            self._keep = value
            self.keepChanged.emit()
            self._save()


# --------------------------------------------------------------------------
def main() -> int:
    QQuickStyle.setStyle("Basic")  # plain base style so our own styling shows
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Prompt")

    backend = PromptBackend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(QUrl.fromLocalFile(str(QML_FILE)))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
