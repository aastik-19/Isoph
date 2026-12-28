import QtQuick
import QtQuick.Window

// Full-screen overlay shown while you pick the area to capture.
// It displays the frozen screenshot (served from memory by pet.py), dimmed,
// with the selected part left bright.
Window {
    id: win
    title: "Select an area"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "black"
    screen: Qt.application.screens[pet.snipScreenIndex]
    visibility: pet.snipActive ? Window.FullScreen : Window.Hidden

    // selection, in window coordinates
    property real sx: 0
    property real sy: 0
    property real ex: 0
    property real ey: 0
    property bool dragging: false
    property bool hasSel: false
    readonly property real selX: Math.min(sx, ex)
    readonly property real selY: Math.min(sy, ey)
    readonly property real selW: Math.abs(ex - sx)
    readonly property real selH: Math.abs(ey - sy)
    readonly property color dim: "#99000000"

    onVisibleChanged: {
        if (visible) {
            hasSel = false
            dragging = false
            requestActivate()
        }
    }

    Shortcut {
        sequences: ["Escape"]
        context: Qt.ApplicationShortcut
        enabled: pet.snipActive
        onActivated: pet.cancelSnip()
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: pet.cancelSnip()

        // the frozen screen
        Image {
            anchors.fill: parent
            source: pet.snipSource
            cache: false
            fillMode: Image.Stretch
            smooth: true
        }

        // dim everything except the selection
        Rectangle {   // top (or everything while nothing is selected)
            x: 0; y: 0
            width: parent.width
            height: win.hasSel ? win.selY : parent.height
            color: win.dim
        }
        Rectangle {   // bottom
            visible: win.hasSel
            x: 0; y: win.selY + win.selH
            width: parent.width
            height: parent.height - y
            color: win.dim
        }
        Rectangle {   // left
            visible: win.hasSel
            x: 0; y: win.selY
            width: win.selX
            height: win.selH
            color: win.dim
        }
        Rectangle {   // right
            visible: win.hasSel
            x: win.selX + win.selW; y: win.selY
            width: parent.width - x
            height: win.selH
            color: win.dim
        }

        // selection outline
        Rectangle {
            visible: win.hasSel
            x: win.selX; y: win.selY
            width: win.selW; height: win.selH
            color: "transparent"
            border.width: 2
            border.color: "#89b4fa"
        }

        // size of the selection, in real screen pixels
        Rectangle {
            visible: win.hasSel && win.selW > 1 && win.selH > 1
            x: Math.max(0, Math.min(win.selX, parent.width - width))
            y: win.selY > 38 ? win.selY - 34 : win.selY + 8
            width: sizeText.implicitWidth + 20
            height: 26
            radius: 13
            color: "#313244"
            border.width: 1
            border.color: "#585b70"
            Text {
                id: sizeText
                anchors.centerIn: parent
                color: "#cdd6f4"
                font.pixelSize: 12
                text: Math.round(win.selW / win.width * pet.snipPxWidth)
                      + " \u00d7 "
                      + Math.round(win.selH / win.height * pet.snipPxHeight)
            }
        }

        // hint
        Rectangle {
            visible: !win.hasSel
            anchors.horizontalCenter: parent.horizontalCenter
            y: 36
            width: hintText.implicitWidth + 36
            height: 38
            radius: 19
            color: "#313244"
            border.width: 1
            border.color: "#585b70"
            Text {
                id: hintText
                anchors.centerIn: parent
                color: "#cdd6f4"
                font.pixelSize: 14
                text: "Drag over the area you want. Press Esc to cancel."
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.CrossCursor

            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    pet.cancelSnip()
                    return
                }
                win.dragging = true
                win.hasSel = false
                win.sx = win.ex = Math.max(0, Math.min(win.width, mouse.x))
                win.sy = win.ey = Math.max(0, Math.min(win.height, mouse.y))
            }
            onPositionChanged: (mouse) => {
                if (!win.dragging)
                    return
                win.ex = Math.max(0, Math.min(win.width, mouse.x))
                win.ey = Math.max(0, Math.min(win.height, mouse.y))
                win.hasSel = true
            }
            onReleased: (mouse) => {
                if (!win.dragging)
                    return
                win.dragging = false
                if (win.selW < 6 || win.selH < 6) {   // just a click: start over
                    win.hasSel = false
                    return
                }
                pet.finishSnip(win.selX / win.width, win.selY / win.height,
                               win.selW / win.width, win.selH / win.height)
                win.hasSel = false
            }
        }
    }
}
