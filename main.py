"""
main.py - start everything:   python main.py

Opens
    * the main window (main.qml): vertical tabs for Pet, Sprites, Prompt, Reminders
    * the pet (pet.qml): transparent, borderless, bottom-right of the screen
    * the screenshot overlay (snip.qml): hidden until you click the pet
    * the dialogue box (bubble.qml): a speech bubble above the pet, shown for reminders

Files that must sit next to this one:
    main.qml  pet.qml  snip.qml  bubble.qml  sprite.qml  prompt.qml  reminder.qml
    sprite.py  prompt.py  reminder.py  pet.py  bubble.py
"""

import sys
from pathlib import Path

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

from bubble import BubbleController
from pet import PetController
from prompt import PromptBackend
from reminder import ReminderBackend
from sprite import SpriteBackend

BASE_DIR = Path(__file__).resolve().parent


def build(warnings_sink: list | None = None):
    """Create the app, the backends and all windows. Returns (app, engine, keep_alive)."""
    QQuickStyle.setStyle("Basic")           # plain base style so our own styling shows
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Pet")

    sprite = SpriteBackend()
    prompt = PromptBackend()
    reminder = ReminderBackend()
    pet = PetController()
    bubble = BubbleController()

    # the pet follows the sprite chosen in the Sprites tab, and lets go of a
    # sprite file before it is deleted (Windows can't delete open files)
    sprite.selectedChanged.connect(pet.refreshSprite)
    sprite.spritesChanged.connect(pet.refreshSprite)
    sprite.releasing.connect(pet.releaseSprite)
    sprite.removeFinished.connect(pet.refreshSprite)

    # reminders are shown in the pet's dialogue box; the box hides while a
    # screenshot is being taken so it never ends up in the picture
    reminder.fired.connect(bubble.showReminder)
    pet.capturingChanged.connect(lambda: bubble.setSuppressed(pet.capturing))

    engine = QQmlApplicationEngine()
    if warnings_sink is not None:
        engine.warnings.connect(lambda ws: warnings_sink.extend(w.toString() for w in ws))
    engine.addImageProvider("snip", pet.provider)

    ctx = engine.rootContext()
    ctx.setContextProperty("pet", pet)
    ctx.setContextProperty("bubble", bubble)
    ctx.setContextProperty("spriteBackend", sprite)
    ctx.setContextProperty("promptBackend", prompt)
    ctx.setContextProperty("reminderBackend", reminder)

    for name in ("main.qml", "pet.qml", "snip.qml", "bubble.qml"):
        engine.load(QUrl.fromLocalFile(str(BASE_DIR / name)))

    keep_alive = {"sprite": sprite, "prompt": prompt, "reminder": reminder, "pet": pet, "bubble": bubble}
    return app, engine, keep_alive


def main() -> int:
    app, engine, keep_alive = build()
    if len(engine.rootObjects()) != 4:      # main window, pet, overlay, dialogue box
        print("Some windows failed to load. Check the messages above.", file=sys.stderr)
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
