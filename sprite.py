"""
sprite.py - sprite selection screen (PySide6 + QML)

Layout on disk:
    sprite.py
    sprite.qml
    sprites/                <- your sprites live here (created automatically)
    sprite_settings.json    <- remembers which sprite is active (created automatically)

Run it on its own:      python sprite.py
Use it in your pet:     from sprite import get_selected_sprite_path
                        path = get_selected_sprite_path()   # Path or None
"""

import json
import shutil
import sys
from pathlib import Path

from PySide6.QtCore import Property, QObject, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication, QImageReader
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

BASE_DIR = Path(__file__).resolve().parent
SPRITES_DIR = BASE_DIR / "sprites"
SETTINGS_FILE = BASE_DIR / "sprite_settings.json"
QML_FILE = BASE_DIR / "sprite.qml"

EXTENSIONS = {".png", ".gif", ".jpg", ".jpeg", ".webp"}


# --------------------------------------------------------------------------
# helpers (usable from the rest of your app)
# --------------------------------------------------------------------------
def list_sprite_files() -> list[Path]:
    """All sprite files currently in the sprites folder, sorted by name."""
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    files = [
        p for p in SPRITES_DIR.iterdir()
        if p.is_file() and p.suffix.lower() in EXTENSIONS
    ]
    return sorted(files, key=lambda p: p.name.lower())


def _load_selected_name() -> str:
    try:
        data = json.loads(SETTINGS_FILE.read_text(encoding="utf-8"))
        name = data.get("selected", "")
        return name if isinstance(name, str) else ""
    except (OSError, ValueError):
        return ""


def _save_selected_name(name: str) -> None:
    try:
        SETTINGS_FILE.write_text(
            json.dumps({"selected": name}, indent=2), encoding="utf-8"
        )
    except OSError as exc:
        print(f"[sprite] could not save settings: {exc}", file=sys.stderr)


def get_selected_sprite_path() -> Path | None:
    """Path of the active sprite, or None if nothing is selected / file is gone."""
    name = _load_selected_name()
    if not name:
        return None
    path = SPRITES_DIR / name
    return path if path.is_file() else None


# --------------------------------------------------------------------------
# backend exposed to QML as `backend`
# --------------------------------------------------------------------------
class SpriteBackend(QObject):
    spritesChanged = Signal()
    selectedChanged = Signal()
    message = Signal(str)  # short status text for the toast in the UI

    def __init__(self) -> None:
        super().__init__()
        SPRITES_DIR.mkdir(parents=True, exist_ok=True)
        self._sprites: list[dict] = []
        self._selected = _load_selected_name()
        self.refresh()

    # ---- properties ------------------------------------------------------
    @Property("QVariantList", notify=spritesChanged)
    def sprites(self):
        return self._sprites

    @Property(str, notify=selectedChanged)
    def selected(self):
        return self._selected

    # ---- internal --------------------------------------------------------
    def refresh(self) -> None:
        """Re-scan the sprites folder (this is what registers new files)."""
        self._sprites = [
            {
                "name": p.stem,
                "fileName": p.name,
                "url": QUrl.fromLocalFile(str(p)).toString(),
                "kind": p.suffix.lstrip(".").upper().replace("JPEG", "JPG"),
            }
            for p in list_sprite_files()
        ]
        self.spritesChanged.emit()

        # the active sprite may have been deleted outside the app
        if self._selected and not (SPRITES_DIR / self._selected).is_file():
            self._set_selected("")

    def _set_selected(self, name: str) -> None:
        if name != self._selected:
            self._selected = name
            _save_selected_name(name)
            self.selectedChanged.emit()

    @staticmethod
    def _to_path(value) -> Path | None:
        """Turn a QUrl / file:// string / plain path into a Path."""
        if isinstance(value, QUrl):
            local = value.toLocalFile()
        elif isinstance(value, str):
            local = QUrl(value).toLocalFile() if value.startswith("file:") else value
        else:
            return None
        return Path(local) if local else None

    @staticmethod
    def _unique_destination(file_name: str) -> Path:
        dest = SPRITES_DIR / file_name
        stem, suffix, n = dest.stem, dest.suffix, 2
        while dest.exists():
            dest = SPRITES_DIR / f"{stem} ({n}){suffix}"
            n += 1
        return dest

    # ---- slots called from QML ------------------------------------------
    @Slot(str)
    def select(self, file_name: str) -> None:
        if (SPRITES_DIR / Path(file_name).name).is_file():
            self._set_selected(Path(file_name).name)

    @Slot("QVariantList")
    def importFiles(self, urls) -> None:
        """Copy the chosen image files into the sprites folder."""
        imported, rejected = 0, 0
        for value in urls:
            src = self._to_path(value)
            if src is None or not src.is_file():
                rejected += 1
                continue
            if src.suffix.lower() not in EXTENSIONS or not QImageReader(str(src)).canRead():
                rejected += 1
                continue
            try:
                if src.resolve().parent == SPRITES_DIR.resolve():
                    continue  # already in the sprites folder
                shutil.copy2(src, self._unique_destination(src.name))
                imported += 1
            except OSError as exc:
                print(f"[sprite] could not import {src}: {exc}", file=sys.stderr)
                rejected += 1

        if imported:
            self.refresh()

        if imported and not rejected:
            self.message.emit(f"Imported {imported} sprite" + ("s" if imported != 1 else ""))
        elif imported:
            self.message.emit(f"Imported {imported}, skipped {rejected} that couldn't be read")
        elif rejected:
            self.message.emit("That file isn't a supported image (PNG, GIF, JPG or WebP)")

    @Slot(str)
    def removeSprite(self, file_name: str) -> None:
        """Delete a sprite file from the sprites folder."""
        target = SPRITES_DIR / Path(file_name).name  # .name blocks path tricks
        if not target.is_file():
            self.refresh()
            return
        try:
            target.unlink()
        except OSError as exc:
            print(f"[sprite] could not remove {target}: {exc}", file=sys.stderr)
            self.message.emit("Couldn't remove that sprite. Is another program using it?")
            return
        if self._selected == target.name:
            self._set_selected("")
        self.refresh()
        self.message.emit("Sprite removed")


# --------------------------------------------------------------------------
def main() -> int:
    QQuickStyle.setStyle("Basic")  # plain base style so our own styling shows
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Sprites")

    backend = SpriteBackend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(QUrl.fromLocalFile(str(QML_FILE)))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
