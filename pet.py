"""
pet.py - the desktop pet (backend for pet.qml and snip.qml)

The pet is a transparent, borderless window in the bottom-right corner of the
screen. It has no behaviour of its own: when you click it,
  1. the pet hides for a moment and the screen is grabbed,
  2. the screen is shown dimmed (snip.qml) and you drag over the area you want,
  3. the selected area is copied to the clipboard.
Nothing is ever written to disk.

Used by main.py.
"""

import shutil
import subprocess
import sys
from pathlib import Path

from PySide6.QtCore import Property, QObject, QPoint, QRect, QTimer, QUrl, Signal, Slot
from PySide6.QtGui import QGuiApplication, QImage, QImageReader
from PySide6.QtQuick import QQuickImageProvider

from sprite import get_selected_sprite_path

PET_SIZE = 200          # window size in pixels (the pet is drawn to fit it)
PET_MARGIN = 24         # gap to the screen edges
CAPTURE_DELAY_MS = 220  # time for the pet window to disappear before grabbing
MAX_FRAMES = 40         # animated sprites: frames looked at to find the visible area
ALPHA_CUTOFF = 16       # pixels fainter than this (out of 255) don't count as "visible"


# --------------------------------------------------------------------------
# where the visible part of a sprite is (so the dialogue box can sit right above it)
# --------------------------------------------------------------------------
_CUTOFF_TABLE = bytes(0 if v <= ALPHA_CUTOFF else 255 for v in range(256))


def opaque_bounds(path: Path) -> tuple[float, float]:
    """(top, centre_x) of the visible pixels of a sprite, as fractions 0..1 of the image.

    Transparent borders are ignored; for animated sprites the highest point of
    any frame counts. Unreadable or fully transparent images give (0.0, 0.5).
    """
    reader = QImageReader(str(path))
    top = left = right = None
    width = height = 0
    for _ in range(MAX_FRAMES):
        img = reader.read()
        if img.isNull():
            break
        alpha = img.convertToFormat(QImage.Format.Format_Alpha8)
        data = bytes(alpha.constBits())
        stride, width, height = alpha.bytesPerLine(), alpha.width(), alpha.height()
        for y in range(height):
            row = data[y * stride:y * stride + width].translate(_CUTOFF_TABLE)
            trimmed = row.lstrip(b"\x00")
            if not trimmed:
                continue                       # fully transparent row
            row_left = width - len(trimmed)
            row_right = len(row.rstrip(b"\x00")) - 1
            top = y if top is None else min(top, y)
            left = row_left if left is None else min(left, row_left)
            right = row_right if right is None else max(right, row_right)
    if top is None or width == 0 or height == 0:
        return 0.0, 0.5
    return top / height, (left + right + 1) / 2 / width


# --------------------------------------------------------------------------
# screen grabbing
# --------------------------------------------------------------------------
def _is_blank(img: QImage) -> bool:
    """True if a sample of pixels is all pure black (a failed grab looks like this)."""
    w, h = img.width(), img.height()
    if w == 0 or h == 0:
        return True
    for iy in range(8):
        for ix in range(8):
            c = img.pixelColor(min(w - 1, ix * w // 8 + w // 16),
                               min(h - 1, iy * h // 8 + h // 16))
            if c.red() or c.green() or c.blue():
                return False
    return True


def _grab_with_grim(screen) -> QImage | None:
    """Linux/Wayland fallback: Qt can't grab other apps' windows there, grim can."""
    if not sys.platform.startswith("linux") or shutil.which("grim") is None:
        return None
    commands = [["grim", "-o", screen.name(), "-"]]
    if len(QGuiApplication.screens()) == 1:
        commands.append(["grim", "-"])
    for cmd in commands:
        try:
            result = subprocess.run(cmd, capture_output=True, timeout=5)
        except (OSError, subprocess.SubprocessError):
            continue
        if result.returncode == 0 and result.stdout:
            img = QImage.fromData(result.stdout, "PNG")
            if not img.isNull():
                return img
    return None


def grab_screen(screen) -> QImage:
    """Full-resolution picture of one screen (null QImage if nothing worked)."""
    pix = screen.grabWindow(0)
    img = pix.toImage() if not pix.isNull() else QImage()
    if img.isNull() or _is_blank(img):
        fallback = _grab_with_grim(screen)
        if fallback is not None:
            return fallback
    return img


# --------------------------------------------------------------------------
# hands the grabbed picture to QML without saving it anywhere
# --------------------------------------------------------------------------
class SnipImageProvider(QQuickImageProvider):
    def __init__(self) -> None:
        super().__init__(QQuickImageProvider.ImageType.Image)
        self.image = QImage()

    def requestImage(self, image_id, size, requested_size):
        return self.image


# --------------------------------------------------------------------------
# controller exposed to QML as `pet`
# --------------------------------------------------------------------------
class PetController(QObject):
    spriteUrlChanged = Signal()
    spriteBoxChanged = Signal()   # where the visible part of the sprite is
    headChanged = Signal()        # where the top of the pet's head is on screen
    petShownChanged = Signal()
    petEnabledChanged = Signal()
    capturingChanged = Signal()   # true while the pet is hidden for a screenshot
    geometryChanged = Signal()
    snipActiveChanged = Signal()
    snipSourceChanged = Signal()
    snipScreenIndexChanged = Signal()
    snipPixelSizeChanged = Signal()
    notice = Signal(str)   # short message shown by the pet ("Copied to clipboard")

    def __init__(self) -> None:
        super().__init__()
        self.provider = SnipImageProvider()

        self._sprite_url = ""
        self._sprite_top = 0.0        # visible top of the sprite, fraction of the image height
        self._sprite_cx = 0.5         # visible centre of the sprite, fraction of the image width
        self._head_x = PET_SIZE / 2   # top of the pet's head in pet-window coordinates (set by pet.qml)
        self._head_y = 16.0
        self._enabled = True          # the "show pet" switch in the Pet tab
        self._hidden = False          # hidden for a moment while grabbing
        self._busy = False            # a capture is in progress
        self._pet_x = 0
        self._pet_y = 0
        self._area_top = 0

        self._snip_active = False
        self._snip_source = ""
        self._snip_screen_index = 0
        self._px_w = 0
        self._px_h = 0
        self._image = QImage()
        self._counter = 0

        self._place()
        screen = QGuiApplication.primaryScreen()
        if screen is not None:
            screen.availableGeometryChanged.connect(self._place)
        self.refreshSprite()

    # ---- properties read by QML ------------------------------------------
    @Property(int, constant=True)
    def petSize(self):
        return PET_SIZE

    @Property(int, notify=geometryChanged)
    def petX(self):
        return self._pet_x

    @Property(int, notify=geometryChanged)
    def petY(self):
        return self._pet_y

    @Property(int, notify=geometryChanged)
    def areaTop(self):
        return self._area_top

    @Property(bool, notify=capturingChanged)
    def capturing(self):
        return self._hidden

    @Property(str, notify=spriteUrlChanged)
    def spriteUrl(self):
        return self._sprite_url

    @Property(float, notify=spriteBoxChanged)
    def spriteTop(self):
        return self._sprite_top

    @Property(float, notify=spriteBoxChanged)
    def spriteCenterX(self):
        return self._sprite_cx

    @Property(float, notify=headChanged)
    def headX(self):
        return self._head_x

    @Property(float, notify=headChanged)
    def headY(self):
        return self._head_y

    @Property(bool, notify=petEnabledChanged)
    def petEnabled(self):
        return self._enabled

    @Property(bool, notify=petShownChanged)
    def petShown(self):
        return self._enabled and not self._hidden

    @Property(bool, notify=snipActiveChanged)
    def snipActive(self):
        return self._snip_active

    @Property(str, notify=snipSourceChanged)
    def snipSource(self):
        return self._snip_source

    @Property(int, notify=snipScreenIndexChanged)
    def snipScreenIndex(self):
        return self._snip_screen_index

    @Property(int, notify=snipPixelSizeChanged)
    def snipPxWidth(self):
        return self._px_w

    @Property(int, notify=snipPixelSizeChanged)
    def snipPxHeight(self):
        return self._px_h

    # ---- placement ---------------------------------------------------------
    def _place(self) -> None:
        screen = QGuiApplication.primaryScreen()
        if screen is None:
            return
        geo = screen.availableGeometry()      # excludes the taskbar
        self._pet_x = geo.x() + geo.width() - PET_SIZE - PET_MARGIN
        self._pet_y = geo.y() + geo.height() - PET_SIZE - PET_MARGIN
        self._area_top = geo.y()
        self.geometryChanged.emit()

    # ---- sprite -------------------------------------------------------------
    @Slot()
    def refreshSprite(self) -> None:
        """Show whichever sprite is selected in the Sprites tab (or the built-in pet)."""
        path = get_selected_sprite_path()
        url = QUrl.fromLocalFile(str(path)).toString() if path else ""
        if url != self._sprite_url:
            self._set_sprite(url, path)

    def _set_sprite(self, url: str, path: Path | None) -> None:
        # the visible-area numbers go out first so everything that follows the
        # url already sees matching values
        self._sprite_top, self._sprite_cx = opaque_bounds(path) if path else (0.0, 0.5)
        self.spriteBoxChanged.emit()
        self._sprite_url = url
        self.spriteUrlChanged.emit()

    @Slot(float, float)
    def setHead(self, x: float, y: float) -> None:
        """pet.qml reports where the top of the visible pet is (window coordinates)."""
        if x != self._head_x or y != self._head_y:
            self._head_x, self._head_y = x, y
            self.headChanged.emit()

    @Slot(str)
    def releaseSprite(self, file_name: str) -> None:
        """Let go of a sprite file that is about to be deleted (Windows keeps open files locked)."""
        if self._sprite_url and Path(QUrl(self._sprite_url).toLocalFile()).name == file_name:
            self._set_sprite("", None)

    # ---- show / hide switch ----------------------------------------------------
    @Slot(bool)
    def setPetEnabled(self, value: bool) -> None:
        if value != self._enabled:
            self._enabled = value
            self.petEnabledChanged.emit()
            self.petShownChanged.emit()

    # ---- capture ---------------------------------------------------------------
    @Slot()
    def capture(self) -> None:
        """Called when the pet is clicked."""
        if self._busy:
            return
        self._busy = True
        self._hidden = True
        self.capturingChanged.emit()
        self.petShownChanged.emit()
        QTimer.singleShot(CAPTURE_DELAY_MS, self._grab)

    def _target_screen(self):
        centre = QPoint(self._pet_x + PET_SIZE // 2, self._pet_y + PET_SIZE // 2)
        return QGuiApplication.screenAt(centre) or QGuiApplication.primaryScreen()

    def _grab(self) -> None:
        try:
            screen = self._target_screen()
            image = grab_screen(screen)
            if image.isNull():
                raise RuntimeError("empty screenshot")
            index = QGuiApplication.screens().index(screen)
        except Exception as exc:  # any failure must give the pet back
            print(f"[pet] screen grab failed: {exc}", file=sys.stderr)
            self._finish("Couldn't capture the screen")
            return

        self._image = image
        self.provider.image = image
        self._counter += 1
        self._px_w, self._px_h = image.width(), image.height()
        self.snipPixelSizeChanged.emit()
        self._snip_screen_index = index
        self.snipScreenIndexChanged.emit()
        self._snip_source = f"image://snip/{self._counter}"   # new id = never a cached picture
        self.snipSourceChanged.emit()
        self._snip_active = True
        self.snipActiveChanged.emit()

    def _finish(self, message: str = "") -> None:
        """Close the overlay, bring the pet back, forget the screenshot."""
        was_active = self._snip_active
        self._snip_active = False
        self._snip_source = ""
        self._image = QImage()
        self.provider.image = QImage()
        self._busy = False
        self._hidden = False
        if was_active:
            self.snipActiveChanged.emit()
        self.snipSourceChanged.emit()
        self.capturingChanged.emit()
        self.petShownChanged.emit()
        if message:
            self.notice.emit(message)

    @Slot(float, float, float, float)
    def finishSnip(self, fx: float, fy: float, fw: float, fh: float) -> None:
        """Called by the overlay with the selection as fractions (0..1) of the screen."""
        if not self._snip_active:
            return
        img = self._image
        w, h = img.width(), img.height()
        rect = QRect(round(fx * w), round(fy * h), round(fw * w), round(fh * h)).intersected(img.rect())
        if rect.width() < 1 or rect.height() < 1:
            self._finish()
            return
        QGuiApplication.clipboard().setImage(img.copy(rect))
        self._finish("Copied to clipboard")

    @Slot()
    def cancelSnip(self) -> None:
        if self._snip_active:
            self._finish()
