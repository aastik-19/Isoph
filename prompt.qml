import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    width: 540
    height: 680
    minimumWidth: 440
    minimumHeight: 580
    visible: true
    title: "Prompt for your next capture"
    color: theme.bg

    // ---- theme: same palette as the sprite screen ---------------------------
    QtObject {
        id: theme
        readonly property color bg: "#101319"
        readonly property color surface: "#171b23"
        readonly property color surfaceHi: "#1e232d"
        readonly property color inset: "#0d1016"
        readonly property color border: "#262c38"
        readonly property color borderHi: "#363e4f"
        readonly property color text: "#e8ecf3"
        readonly property color muted: "#8a93a6"
        readonly property color accent: "#5eead4"
        readonly property color accentHi: "#8ff3e3"
        readonly property color accentText: "#06201c"
        readonly property color danger: "#ff6b7a"
    }

    readonly property bool hasPresets: backend.presets.length > 0
    readonly property bool hasPreview: backend.preview.length > 0

    // Small reusable button. Colours come in as properties because inline
    // components can't see the outer ids.
    component PillButton: Rectangle {
        id: btn
        property string label: ""
        property color fill: "#5eead4"
        property color fillHover: "#8ff3e3"
        property color labelColor: "#06201c"
        property color outline: "transparent"
        signal clicked()

        implicitWidth: lbl.implicitWidth + 36
        implicitHeight: 42
        radius: 12
        opacity: enabled ? 1 : 0.45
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

    Connections {
        target: backend
        function onMessage(text) { toast.show(text) }
        function onNoteChanged() {
            // keep the text box in step when the backend clears or changes the note
            if (noteField.text !== backend.note)
                noteField.text = backend.note
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 20

        // ---- header ------------------------------------------------------------
        ColumnLayout {
            spacing: 3
            Text {
                text: "Prompt"
                color: theme.text
                font.pixelSize: 28
                font.weight: Font.DemiBold
            }
            Text {
                text: "Choose what gets sent with your next screenshot"
                color: theme.muted
                font.pixelSize: 13
            }
        }

        // ---- quick prompts -------------------------------------------------------
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 120
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Quick prompts"
                    color: theme.text
                    font.pixelSize: 15
                    font.weight: Font.Medium
                }
                Item { Layout.fillWidth: true }
                Text {
                    id: restoreLink
                    visible: root.hasPresets
                    text: "Restore defaults"
                    color: restoreMa.containsMouse ? theme.text : theme.muted
                    font.pixelSize: 13
                    Behavior on color { ColorAnimation { duration: 120 } }
                    MouseArea {
                        id: restoreMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.restoreDefaults()
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: flick
                    anchors.fill: parent
                    visible: root.hasPresets
                    clip: true
                    contentWidth: width
                    contentHeight: flow.height + 16
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    Flow {
                        id: flow
                        x: 6
                        y: 8
                        width: flick.width - 14
                        spacing: 10

                        Repeater {
                            model: backend.presets

                            delegate: Rectangle {
                                id: chip
                                required property var modelData
                                readonly property bool on: backend.selectedIds.indexOf(modelData.id) >= 0
                                readonly property bool hov: chipHover.hovered

                                height: 38
                                width: Math.min(chipLabel.implicitWidth + 34, flow.width)
                                radius: 19
                                color: on ? (hov ? theme.accentHi : theme.accent)
                                          : (hov ? theme.surfaceHi : theme.surface)
                                border.width: 1
                                border.color: on ? theme.accent : (hov ? theme.borderHi : theme.border)
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: chipLabel
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 17
                                    width: Math.min(implicitWidth, chip.width - 34)
                                    text: chip.modelData.label
                                    elide: Text.ElideRight
                                    color: chip.on ? theme.accentText : theme.text
                                    font.pixelSize: 14
                                    font.weight: Font.Medium
                                }

                                HoverHandler { id: chipHover }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.toggle(chip.modelData.id)
                                }

                                // remove badge, sits on the chip's top-right corner
                                Rectangle {
                                    id: badge
                                    width: 20
                                    height: 20
                                    radius: 10
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: -6
                                    anchors.rightMargin: -6
                                    color: badgeMa.containsMouse ? theme.danger : theme.border
                                    border.width: 1
                                    border.color: theme.bg
                                    opacity: (chip.hov || badgeMa.containsMouse) ? 1 : 0
                                    enabled: opacity > 0.4
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: -1
                                        text: "\u00d7"
                                        color: "white"
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        id: badgeMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: backend.removePreset(chip.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- no chips left ----
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: !root.hasPresets
                    spacing: 12
                    width: Math.min(parent.width - 20, 340)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No prompts saved"
                        color: theme.text
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Write one below and save it as a chip, or bring the defaults back."
                        color: theme.muted
                        font.pixelSize: 13
                        lineHeight: 1.25
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        label: "Restore defaults"
                        fill: theme.accent
                        fillHover: theme.accentHi
                        labelColor: theme.accentText
                        onClicked: backend.restoreDefaults()
                    }
                }
            }
        }

        // ---- your own note ----------------------------------------------------------
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Your own note"
                color: theme.text
                font.pixelSize: 15
                font.weight: Font.Medium
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                TextField {
                    id: noteField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    text: backend.note
                    maximumLength: 300
                    placeholderText: "For example: focus on the code"
                    placeholderTextColor: theme.muted
                    color: theme.text
                    font.pixelSize: 14
                    selectionColor: theme.accent
                    selectedTextColor: theme.accentText
                    leftPadding: 14
                    rightPadding: 14
                    verticalAlignment: TextInput.AlignVCenter
                    onTextEdited: backend.setNote(text)
                    onAccepted: focus = false
                    background: Rectangle {
                        radius: 12
                        color: theme.inset
                        border.width: 1
                        border.color: noteField.activeFocus ? theme.accent : theme.border
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                    }
                }
                PillButton {
                    label: "Save as chip"
                    enabled: backend.note.trim().length > 0
                    fill: theme.surfaceHi
                    fillHover: theme.border
                    labelColor: theme.text
                    outline: theme.border
                    onClicked: backend.saveNoteAsChip()
                }
            }
        }

        // ---- preview -----------------------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: previewCol.implicitHeight + 32
            radius: 14
            color: theme.inset
            border.width: 1
            border.color: root.hasPreview ? theme.borderHi : theme.border

            ColumnLayout {
                id: previewCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 6

                Text {
                    text: "Sent with your next screenshot"
                    color: theme.muted
                    font.pixelSize: 12
                }
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    text: root.hasPreview
                          ? backend.preview
                          : "Nothing selected. Your screenshot goes out on its own."
                    color: root.hasPreview ? theme.text : theme.muted
                    font.pixelSize: 15
                    lineHeight: 1.25
                }
            }
        }

        // ---- footer -----------------------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // switch
            Rectangle {
                id: sw
                Layout.alignment: Qt.AlignVCenter
                width: 46
                height: 26
                radius: 13
                color: backend.keep ? theme.accent : theme.border
                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    y: 3
                    x: backend.keep ? parent.width - width - 3 : 3
                    color: backend.keep ? theme.accentText : theme.text
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.setKeep(!backend.keep)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: "Keep for every capture"
                    color: theme.text
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: backend.keep ? "Used until you change it"
                                       : "Used for your next capture only"
                    color: theme.muted
                    font.pixelSize: 12
                }
            }

            PillButton {
                label: "Clear"
                enabled: root.hasPreview || backend.selectedIds.length > 0
                fill: theme.surfaceHi
                fillHover: theme.border
                labelColor: theme.text
                outline: theme.border
                onClicked: backend.clearSelection()
            }
            PillButton {
                label: "Done"
                fill: theme.accent
                fillHover: theme.accentHi
                labelColor: theme.accentText
                onClicked: root.close()
            }
        }
    }

    // ---- toast ------------------------------------------------------------------------------
    Rectangle {
        id: toast
        property string text: ""
        anchors.right: parent.right
        anchors.rightMargin: 28
        anchors.top: parent.top
        anchors.topMargin: 20
        z: 60
        width: Math.min(toastLabel.implicitWidth + 44, parent.width - 200)
        height: 38
        radius: 19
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
            interval: 2600
            onTriggered: toast.opacity = 0
        }
        function show(t) {
            text = t
            opacity = 1
            toastTimer.restart()
        }
    }
}
