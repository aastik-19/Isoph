import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Item {
    id: root
    required property var backend   // set by main.qml

    // ---- theme: change these to match your reminder window --------------
    QtObject {
        id: theme
        readonly property color bg: "#1e1e2e"
        readonly property color surface: "#313244"
        readonly property color surfaceHi: "#3b3d52"
        readonly property color inset: "#181825"
        readonly property color border: "#45475a"
        readonly property color borderHi: "#585b70"
        readonly property color text: "#cdd6f4"
        readonly property color muted: "#9399b2"
        readonly property color accent: "#89b4fa"
        readonly property color accentHi: "#b4befe"
        readonly property color accentText: "#1e1e2e"
        readonly property color danger: "#f38ba8"
        readonly property int radius: 14
    }

    // ---- state ------------------------------------------------------------
    property string removeTarget: ""   // file name shown in the confirm card
    property bool confirmOpen: false
    property string releasing: ""      // file whose image is unloaded before deleting
    readonly property bool hasSprites: backend.sprites.length > 0

    // Small reusable button. Colours come in as properties because inline
    // components can't see the outer ids.
    component PillButton: Rectangle {
        id: btn
        property string label: ""
        property color fill: "#89b4fa"
        property color fillHover: "#b4befe"
        property color labelColor: "#1e1e2e"
        property color outline: "transparent"
        signal clicked()

        implicitWidth: lbl.implicitWidth + 36
        implicitHeight: 40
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

    // ---- file picker (native dialog on Windows) -----------------------------
    FileDialog {
        id: importDialog
        title: "Import sprites"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.gif *.jpg *.jpeg *.webp)"]
        onAccepted: backend.importFiles(selectedFiles)
    }

    // deleting a file that QML still has open fails on Windows, so the image
    // is unloaded first and the file is removed a moment later
    Timer {
        id: releaseTimer
        objectName: "releaseTimer"
        interval: 160
        onTriggered: {
            backend.removeSprite(root.releasing)
            root.releasing = ""
        }
    }

    Connections {
        target: backend
        function onMessage(text) { toast.show(text) }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.confirmOpen
        onActivated: root.confirmOpen = false
    }

    // ---- main content ---------------------------------------------------------
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 22

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            ColumnLayout {
                spacing: 3
                Text {
                    text: "Sprites"
                    color: theme.text
                    font.pixelSize: 28
                    font.weight: Font.DemiBold
                }
                Text {
                    text: root.hasSprites
                          ? (backend.sprites.length === 1 ? "1 sprite" : backend.sprites.length + " sprites")
                            + " in your library"
                          : "Your library is empty"
                    color: theme.muted
                    font.pixelSize: 13
                }
            }

            Item { Layout.fillWidth: true }

            PillButton {
                visible: root.hasSprites
                label: "Import sprite"
                fill: theme.accent
                fillHover: theme.accentHi
                labelColor: theme.accentText
                onClicked: importDialog.open()
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ---- grid of sprites ----
            GridView {
                id: grid
                anchors.fill: parent
                visible: root.hasSprites
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                readonly property int cols: Math.max(2, Math.floor(width / 200))
                cellWidth: Math.floor(width / cols)
                cellHeight: Math.round(cellWidth * 1.16)
                model: backend.sprites
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    id: cell
                    required property var modelData
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        id: card
                        anchors.fill: parent
                        anchors.margins: 7
                        radius: theme.radius
                        readonly property bool active: backend.selected === cell.modelData.fileName
                        readonly property bool hovered: hover.hovered
                        color: hovered ? theme.surfaceHi : theme.surface
                        border.width: active ? 2 : 1
                        border.color: active ? theme.accent : (hovered ? theme.borderHi : theme.border)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        HoverHandler { id: hover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.select(cell.modelData.fileName)
                        }

                        // preview
                        Rectangle {
                            id: stage
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 10
                            height: card.height - 70
                            radius: 10
                            color: theme.inset
                            clip: true

                            AnimatedImage {
                                anchors.centerIn: parent
                                width: parent.width - 24
                                height: parent.height - 24
                                fillMode: Image.PreserveAspectFit
                                cache: false
                                playing: true
                                // crisp edges for small pixel-art sprites
                                smooth: implicitWidth > 160
                                source: root.releasing === cell.modelData.fileName
                                        ? "" : cell.modelData.url
                            }

                            Rectangle {
                                visible: card.active
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: 8
                                width: badgeText.implicitWidth + 18
                                height: 22
                                radius: 11
                                color: theme.accent
                                Text {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: "Active"
                                    color: theme.accentText
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        // name + type
                        Text {
                            anchors.left: parent.left
                            anchors.right: kindText.left
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 14
                            anchors.rightMargin: 8
                            anchors.bottomMargin: 16
                            text: cell.modelData.name
                            elide: Text.ElideRight
                            color: theme.text
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                        Text {
                            id: kindText
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: 14
                            anchors.bottomMargin: 17
                            text: cell.modelData.kind
                            color: theme.muted
                            font.pixelSize: 12
                        }

                        // remove button (appears on hover)
                        Rectangle {
                            id: removeBtn
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 16
                            width: 28
                            height: 28
                            radius: 14
                            color: removeMa.containsMouse ? theme.danger : "#cc181825"
                            opacity: (card.hovered || removeMa.containsMouse) ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -1
                                text: "\u00d7"
                                color: removeMa.containsMouse ? theme.bg : theme.text
                                font.pixelSize: 20
                            }
                            MouseArea {
                                id: removeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.removeTarget = cell.modelData.fileName
                                    root.confirmOpen = true
                                }
                            }
                        }
                    }
                }
            }

            // ---- empty state ----
            ColumnLayout {
                anchors.centerIn: parent
                visible: !root.hasSprites
                spacing: 14
                width: Math.min(parent.width - 40, 380)

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 84
                    height: 84
                    radius: 22
                    color: theme.surface
                    border.width: 1
                    border.color: theme.border
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        text: "+"
                        color: theme.accent
                        font.pixelSize: 40
                        font.weight: Font.Light
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    text: "No sprites yet"
                    color: theme.text
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "Import a PNG, GIF, JPG or WebP. It's copied into the sprites folder, so you can delete the original afterwards."
                    color: theme.muted
                    font.pixelSize: 14
                    lineHeight: 1.25
                }
                PillButton {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    label: "Import a sprite"
                    fill: theme.accent
                    fillHover: theme.accentHi
                    labelColor: theme.accentText
                    onClicked: importDialog.open()
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "You can also drop files anywhere in this window."
                    color: theme.muted
                    font.pixelSize: 12
                }
            }
        }
    }

    // ---- drag & drop import -----------------------------------------------------
    DropArea {
        id: dropArea
        anchors.fill: parent
        onDropped: (drop) => {
            if (drop.hasUrls)
                backend.importFiles(drop.urls)
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 10
        radius: 18
        color: "#1a89b4fa"
        border.width: 2
        border.color: theme.accent
        opacity: dropArea.containsDrag ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Text {
            anchors.centerIn: parent
            text: "Drop to import"
            color: theme.accent
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
    }

    // ---- remove confirmation --------------------------------------------------------
    Rectangle {
        id: confirmLayer
        anchors.fill: parent
        z: 50
        color: "#b3000000"
        opacity: root.confirmOpen ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }

        MouseArea {                      // click outside to cancel, and block clicks below
            anchors.fill: parent
            onClicked: root.confirmOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 400)
            height: confirmCol.implicitHeight + 52
            radius: 18
            color: theme.surface
            border.width: 1
            border.color: theme.borderHi

            MouseArea { anchors.fill: parent }   // swallow clicks inside the card

            ColumnLayout {
                id: confirmCol
                anchors.fill: parent
                anchors.margins: 26
                spacing: 10

                Text {
                    text: "Remove this sprite?"
                    color: theme.text
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: "\u201c" + root.removeTarget + "\u201d will be deleted from the sprites folder. This can't be undone."
                    color: theme.muted
                    font.pixelSize: 14
                    lineHeight: 1.25
                }
                RowLayout {
                    Layout.topMargin: 14
                    Layout.alignment: Qt.AlignRight
                    spacing: 10

                    PillButton {
                        label: "Cancel"
                        fill: theme.surfaceHi
                        fillHover: theme.border
                        labelColor: theme.text
                        outline: theme.border
                        onClicked: root.confirmOpen = false
                    }
                    PillButton {
                        label: "Remove sprite"
                        fill: theme.danger
                        fillHover: Qt.lighter(theme.danger, 1.12)
                        labelColor: theme.bg
                        onClicked: {
                            root.confirmOpen = false
                            root.releasing = root.removeTarget
                            backend.beginRemove(root.removeTarget)
                            releaseTimer.restart()
                        }
                    }
                }
            }
        }
    }

    // ---- toast ---------------------------------------------------------------------
    Rectangle {
        id: toast
        property string text: ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        z: 60
        width: Math.min(toastLabel.implicitWidth + 44, parent.width - 40)
        height: 42
        radius: 21
        color: theme.surfaceHi
        border.width: 1
        border.color: theme.borderHi
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160 } }

        Text {
            id: toastLabel
            anchors.centerIn: parent
            width: parent.width - 30
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: toast.text
            color: theme.text
            font.pixelSize: 13
        }
        Timer {
            id: toastTimer
            interval: 2800
            onTriggered: toast.opacity = 0
        }
        function show(t) {
            text = t
            opacity = 1
            toastTimer.restart()
        }
    }
}
