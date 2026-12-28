import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

// The pet's dialogue box: a speech bubble above the pet, tail pointing at it.
// It never takes keyboard focus, so a reminder popping up won't steal what
// you are typing in another app.
Window {
    id: win
    title: "Pet message"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: bubble.shown

    readonly property int tailH: 14
    // right edge lines up with the pet window; the tail tip stops 2 px above the top of the
    // visible sprite (pet.headY is measured by pet.qml, transparent borders ignored)
    width: 340
    height: card.height + tailH
    x: pet.petX + pet.petSize - width
    y: Math.max(pet.areaTop, pet.petY + pet.headY - height - 2)

    QtObject {
        id: theme
        readonly property color surface: "#313244"
        readonly property color inset: "#181825"
        readonly property color border: "#585b70"
        readonly property color text: "#cdd6f4"
        readonly property color muted: "#9399b2"
        readonly property color accent: "#89b4fa"
        readonly property color accentHi: "#b4befe"
        readonly property color accentText: "#1e1e2e"
        readonly property color answer: "#a6e3a1"
    }
    readonly property color kindColor: bubble.kind === "answer" ? theme.answer : theme.accent

    // fade in whenever the bubble appears (the contents fade, not the window)
    onVisibleChanged: if (visible) fadeIn.restart()
    NumberAnimation { id: fadeIn; target: stage; property: "opacity"; from: 0; to: 1; duration: 160 }

    Connections {
        target: bubble
        function onCurrentChanged() { scroller.contentY = 0 }
    }

    Item {
        id: stage
        anchors.fill: parent

        // ---- tail (drawn first, the card covers its upper half) ------------------
        Rectangle {
            width: 16
            height: 16
            rotation: 45
            radius: 3
            color: theme.surface
            border.width: 1
            border.color: theme.border
            objectName: "tail"
            // points at the middle of the visible sprite (kept clear of the bubble's rounded corners)
            x: Math.max(28, Math.min(win.width - 28, pet.petX + pet.headX - win.x)) - width / 2
            y: card.height - 7
        }

        // ---- card ---------------------------------------------------------------------------
        Rectangle {
            id: card
            width: parent.width
            height: col.implicitHeight + 32
            radius: 16
            color: theme.surface
            border.width: 1
            border.color: theme.border

            ColumnLayout {
                id: col
                x: 18
                y: 16
                width: card.width - 36
                spacing: 10

                // header: kind + time
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: win.kindColor
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Text {
                        text: bubble.title
                        color: win.kindColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: bubble.meta !== ""
                        implicitWidth: metaText.implicitWidth + 16
                        implicitHeight: 22
                        radius: 11
                        color: theme.inset
                        Text {
                            id: metaText
                            anchors.centerIn: parent
                            text: bubble.meta
                            color: theme.muted
                            font.pixelSize: 12
                        }
                    }
                }

                // message (scrolls when it is long, e.g. an answer from the API)
                Flickable {
                    id: scroller
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(bodyText.implicitHeight, 190)
                    contentWidth: width
                    contentHeight: bodyText.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    Text {
                        id: bodyText
                        width: scroller.width - 8
                        text: bubble.text
                        wrapMode: Text.Wrap
                        color: theme.text
                        font.pixelSize: 15
                        lineHeight: 1.25
                    }
                }

                // footer
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        visible: bubble.queued > 0
                        text: bubble.queued === 1 ? "1 more waiting" : bubble.queued + " more waiting"
                        color: theme.muted
                        font.pixelSize: 12
                    }
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        id: gotIt
                        implicitWidth: gotItText.implicitWidth + 28
                        implicitHeight: 34
                        radius: 10
                        color: gotItMa.pressed ? Qt.darker(theme.accent, 1.15)
                               : (gotItMa.containsMouse ? theme.accentHi : theme.accent)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            id: gotItText
                            anchors.centerIn: parent
                            text: "Got it"
                            color: theme.accentText
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }
                        MouseArea {
                            id: gotItMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bubble.dismiss()
                        }
                    }
                }
            }
        }
    }
}
