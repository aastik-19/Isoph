import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Main window: a vertical tab list on the left (like Zed's vertical tabs),
// the selected page on the right. Minimise it with the normal window button;
// closing it quits the whole app (pet included).
ApplicationWindow {
    id: shell
    title: "Pet"
    width: 1000
    height: 680
    minimumWidth: 780
    minimumHeight: 540
    visible: true
    color: theme.bg
    onClosing: Qt.quit()

    property int current: 0
    property bool collapsed: false
    readonly property var tabs: [
        { label: "Pet",       icon: "paw" },
        { label: "Sprites",   icon: "image" },
        { label: "Prompt",    icon: "chat" },
        { label: "Reminders", icon: "clock" }
    ]

    QtObject {
        id: theme
        readonly property color bg: "#1e1e2e"
        readonly property color mantle: "#181825"
        readonly property color surface: "#313244"
        readonly property color surfaceHi: "#3b3d52"
        readonly property color border: "#45475a"
        readonly property color borderHi: "#585b70"
        readonly property color text: "#cdd6f4"
        readonly property color muted: "#9399b2"
        readonly property color accent: "#89b4fa"
        readonly property color accentHi: "#b4befe"
        readonly property color accentText: "#1e1e2e"
    }

    // ---- small reusable pieces (colours are passed in as properties) -----------
    component PillButton: Rectangle {
        id: btn
        property string label: ""
        property color fill: "#89b4fa"
        property color fillHover: "#b4befe"
        property color labelColor: "#1e1e2e"
        property color outline: "transparent"
        signal clicked()

        implicitWidth: lbl.implicitWidth + 36
        implicitHeight: 42
        radius: 12
        color: ma.pressed ? Qt.darker(fill, 1.15) : (ma.containsMouse ? fillHover : fill)
        border.width: 1
        border.color: outline
        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            id: lbl
            anchors.centerIn: parent
            text: btn.label
            color: btn.labelColor
            font.pixelSize: 14
            font.weight: Font.Medium
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component Toggle: Rectangle {
        id: sw
        property bool checked: false
        property color onColor: "#89b4fa"
        property color offColor: "#45475a"
        property color knobOn: "#1e1e2e"
        property color knobOff: "#cdd6f4"
        signal toggled()

        implicitWidth: 46
        implicitHeight: 26
        radius: 13
        color: checked ? onColor : offColor
        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            width: 20
            height: 20
            radius: 10
            y: 3
            x: sw.checked ? sw.width - width - 3 : 3
            color: sw.checked ? sw.knobOn : sw.knobOff
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }

    component TabIcon: Canvas {
        id: cv
        property string kind: ""
        property color tint: "#cdd6f4"
        implicitWidth: 20
        implicitHeight: 20
        width: 20
        height: 20
        onTintChanged: requestPaint()
        onKindChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = tint
            ctx.fillStyle = tint
            ctx.lineWidth = 1.6
            ctx.lineCap = "round"
            ctx.lineJoin = "round"

            if (kind === "paw") {
                var dots = [[10, 13.2, 3.9], [4.6, 8.6, 1.9], [8.1, 4.9, 1.9], [11.9, 4.9, 1.9], [15.4, 8.6, 1.9]]
                for (var i = 0; i < dots.length; i++) {
                    ctx.beginPath()
                    ctx.arc(dots[i][0], dots[i][1], dots[i][2], 0, Math.PI * 2)
                    ctx.fill()
                }
            } else if (kind === "image") {
                ctx.beginPath()
                ctx.roundedRect(2.5, 3.5, 15, 13, 3, 3)
                ctx.stroke()
                ctx.beginPath()
                ctx.arc(7.4, 8.2, 1.5, 0, Math.PI * 2)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(3.5, 15)
                ctx.lineTo(8, 11.6)
                ctx.lineTo(11, 14)
                ctx.lineTo(13.5, 12)
                ctx.lineTo(16.5, 14.8)
                ctx.stroke()
            } else if (kind === "chat") {
                ctx.beginPath()
                ctx.roundedRect(2.5, 3.5, 15, 10.5, 3, 3)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(6.5, 14)
                ctx.lineTo(6.5, 17.4)
                ctx.lineTo(10, 14)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(6, 7.4)
                ctx.lineTo(14, 7.4)
                ctx.moveTo(6, 10.4)
                ctx.lineTo(11, 10.4)
                ctx.stroke()
            } else if (kind === "clock") {
                ctx.beginPath()
                ctx.arc(10, 10, 7.4, 0, Math.PI * 2)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(10, 5.6)
                ctx.lineTo(10, 10)
                ctx.lineTo(13.2, 12)
                ctx.stroke()
            }
        }
    }

    // ---- keyboard ---------------------------------------------------------------
    Shortcut { sequence: "Ctrl+1"; onActivated: shell.current = 0 }
    Shortcut { sequence: "Ctrl+2"; onActivated: shell.current = 1 }
    Shortcut { sequence: "Ctrl+3"; onActivated: shell.current = 2 }
    Shortcut { sequence: "Ctrl+4"; onActivated: shell.current = 3 }
    Shortcut { sequence: "Ctrl+B"; onActivated: shell.collapsed = !shell.collapsed }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // =========================== vertical tabs ===========================
        Rectangle {
            id: sidebar
            property real animWidth: shell.collapsed ? 64 : 224
            Behavior on animWidth { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Layout.fillHeight: true
            Layout.preferredWidth: animWidth
            color: theme.mantle
            clip: true

            Rectangle {   // divider
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: theme.surface
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                anchors.leftMargin: 10
                anchors.rightMargin: 11
                spacing: 6

                // header: app name + collapse button
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        text: "Pet"
                        color: theme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        opacity: shell.collapsed ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                    Rectangle {
                        id: collapseBtn
                        width: 32
                        height: 32
                        radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: shell.collapsed ? (parent.width - width) / 2 : parent.width - width
                        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        color: collapseMa.containsMouse ? theme.surface : "transparent"
                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -2
                            text: shell.collapsed ? "\u203a" : "\u2039"
                            color: theme.muted
                            font.pixelSize: 24
                        }
                        MouseArea {
                            id: collapseMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shell.collapsed = !shell.collapsed
                        }
                    }
                }

                Item { Layout.preferredHeight: 4 }

                // the tabs
                Repeater {
                    model: shell.tabs

                    delegate: Rectangle {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool active: shell.current === index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 9
                        color: active ? theme.surface : (tabHover.hovered ? theme.bg : "transparent")
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Rectangle {   // active marker
                            visible: tab.active
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 2
                            width: 3
                            height: 18
                            radius: 2
                            color: theme.accent
                        }

                        TabIcon {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            kind: tab.modelData.icon
                            tint: tab.active ? theme.accent : theme.muted
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 42
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            text: tab.modelData.label
                            elide: Text.ElideRight
                            color: tab.active ? theme.text : theme.muted
                            font.pixelSize: 14
                            font.weight: tab.active ? Font.Medium : Font.Normal
                            opacity: shell.collapsed ? 0 : 1
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }

                        HoverHandler { id: tabHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shell.current = tab.index
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    text: "Ctrl+B to collapse"
                    color: theme.muted
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    opacity: shell.collapsed ? 0 : 0.8
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
            }
        }

        // ============================== pages ==============================
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: shell.current

            // ---- Pet ----
            Item {
                ColumnLayout {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 28
                    width: Math.min(parent.width - 56, 560)
                    spacing: 20

                    ColumnLayout {
                        spacing: 3
                        Text {
                            text: "Pet"
                            color: theme.text
                            font.pixelSize: 28
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: "Your pet lives in the bottom-right corner of the screen"
                            color: theme.muted
                            font.pixelSize: 13
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 72
                        radius: 14
                        color: theme.surface

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            spacing: 14

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: "Show pet on screen"
                                    color: theme.text
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                }
                                Text {
                                    text: pet.petEnabled ? "Your pet is on screen" : "Your pet is hidden"
                                    color: theme.muted
                                    font.pixelSize: 12
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Toggle {
                                checked: pet.petEnabled
                                onColor: theme.accent
                                offColor: theme.border
                                knobOn: theme.accentText
                                knobOff: theme.text
                                onToggled: pet.setPetEnabled(!pet.petEnabled)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: howCol.implicitHeight + 40
                        radius: 14
                        color: theme.surface

                        ColumnLayout {
                            id: howCol
                            anchors.fill: parent
                            anchors.margins: 20
                            spacing: 8
                            Text {
                                text: "Taking a screenshot"
                                color: theme.text
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                            Text {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: "Click your pet, then drag over the part of the screen you want. "
                                      + "The selection is copied to your clipboard and isn't saved anywhere. "
                                      + "Press Esc or right-click to cancel."
                                color: theme.muted
                                font.pixelSize: 14
                                lineHeight: 1.25
                            }
                        }
                    }

                    RowLayout {
                        spacing: 10
                        PillButton {
                            label: "Choose a sprite"
                            fill: theme.surface
                            fillHover: theme.surfaceHi
                            labelColor: theme.text
                            outline: theme.border
                            onClicked: shell.current = 1
                        }
                        PillButton {
                            label: "Test the dialogue box"
                            fill: theme.surface
                            fillHover: theme.surfaceHi
                            labelColor: theme.text
                            outline: theme.border
                            onClicked: bubble.showTest()
                        }
                    }
                }
            }

            // ---- Sprites, Prompt, Reminders (their own files) ----
            Loader {
                Component.onCompleted: setSource(Qt.resolvedUrl("sprite.qml"), { "backend": spriteBackend })
            }
            Loader {
                Component.onCompleted: setSource(Qt.resolvedUrl("prompt.qml"), { "backend": promptBackend })
            }
            Loader {
                Component.onCompleted: setSource(Qt.resolvedUrl("reminder.qml"), { "backend": reminderBackend })
            }
        }
    }
}
