import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: win
    required property var backend   // set by main.qml

    QtObject {
        id: theme
        readonly property color bg: "#1e1e2e"
        readonly property color card: "#313244"
        readonly property color accent: "#89b4fa"
        readonly property color accentHover: "#b4befe"
        readonly property color accentPressed: "#74a0e8"
        readonly property color text: "#cdd6f4"
        readonly property color muted: "#7f849c"
        readonly property int radius: 14
    }

    // Number box: type it, click the arrows, or scroll the mouse wheel
    component TimeBox: Column {
        id: box
        property int value: 0
        property int maxValue: 23
        spacing: 2

        function pad(n) { return String(n).padStart(2, "0") }
        function step(d) { value = (value + d + maxValue + 1) % (maxValue + 1) }

        onValueChanged: if (!field.activeFocus) field.text = pad(value)
        Component.onCompleted: field.text = pad(value)

        Rectangle {
            width: 64; height: 26; radius: 8
            color: upArea.containsMouse ? theme.bg : "transparent"
            Text { anchors.centerIn: parent; text: "▲"; font.pixelSize: 12
                color: upArea.containsMouse ? theme.accent : theme.muted }
                MouseArea {
                    id: upArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: box.step(1)
                }
        }

        TextField {
            id: field
            width: 64
            height: 46
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 26
            font.bold: true
            color: theme.accent
            selectByMouse: true
            inputMethodHints: Qt.ImhDigitsOnly
            validator: IntValidator { bottom: 0; top: box.maxValue }

            onActiveFocusChanged: if (activeFocus) selectAll()
            onTextEdited: {
                var n = parseInt(text)
                if (!isNaN(n)) box.value = Math.min(n, box.maxValue)
            }
            onEditingFinished: text = box.pad(box.value)

            Keys.onUpPressed: box.step(1)
            Keys.onDownPressed: box.step(-1)

            background: Rectangle {
                radius: 10
                color: theme.bg
                border.width: field.activeFocus ? 2 : 0
                border.color: theme.accent
            }
        }

        Rectangle {
            width: 64; height: 26; radius: 8
            color: downArea.containsMouse ? theme.bg : "transparent"
            Text { anchors.centerIn: parent; text: "▼"; font.pixelSize: 12
                color: downArea.containsMouse ? theme.accent : theme.muted }
                MouseArea {
                    id: downArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: box.step(-1)
                }
        }

        WheelHandler {
            onWheel: (event) => box.step(event.angleDelta.y > 0 ? 1 : -1)
        }
    }

    ListModel { id: items }

    function addReminder() {
        var t = input.text.trim()
        if (t === "") return
            var h = hourBox.value
            var m = minuteBox.value
            var label = String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0")

            items.append({ title: t, time: label })
            backend.addReminder(t, h, m)
            input.text = ""
    }

    // Start at the current time
    Component.onCompleted: {
        var now = new Date()
        hourBox.value = now.getHours()
        minuteBox.value = now.getMinutes()
    }

    ColumnLayout {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 28
        anchors.bottomMargin: 28
        width: Math.min(parent.width - 56, 560)
        spacing: 16

        Text {
            text: "Reminders"
            color: theme.text
            font.pixelSize: 28
            font.bold: true
        }

        TextField {
            id: input
            Layout.fillWidth: true
            implicitHeight: 48
            placeholderText: "What should I remind you?"
            placeholderTextColor: theme.muted
            color: theme.text
            font.pixelSize: 15
            leftPadding: 16
            onAccepted: win.addReminder()

            background: Rectangle {
                radius: theme.radius
                color: theme.card
                border.width: input.activeFocus ? 2 : 0
                border.color: theme.accent
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredHeight: 130
                Layout.preferredWidth: 190
                radius: theme.radius
                color: theme.card

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    TimeBox { id: hourBox; maxValue: 23 }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ":"
                        font.pixelSize: 28
                        font.bold: true
                        color: theme.text
                    }

                    TimeBox { id: minuteBox; maxValue: 59 }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 130
                radius: theme.radius
                color: addArea.pressed ? theme.accentPressed
                : addArea.containsMouse ? theme.accentHover
                : theme.accent
                scale: addArea.pressed ? 0.96 : 1

                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                Column {
                    anchors.centerIn: parent
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "+"
                        font.pixelSize: 40
                        color: theme.bg
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Add"
                        font.pixelSize: 14
                        font.bold: true
                        color: theme.bg
                    }
                }

                MouseArea {
                    id: addArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.addReminder()
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            clip: true
            model: items

            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 250 }
                NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: 250 }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 200 }
            }
            displaced: Transition {
                NumberAnimation { properties: "y"; duration: 200 }
            }

            delegate: Rectangle {
                required property int index
                required property string title
                required property string time

                width: ListView.view.width
                height: 64
                radius: theme.radius
                color: theme.card

                Rectangle {
                    id: pill
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 68; height: 36
                    radius: 10
                    color: theme.bg

                    Text {
                        anchors.centerIn: parent
                        text: time
                        color: theme.accent
                        font.pixelSize: 16
                        font.bold: true
                    }
                }

                Text {
                    anchors.left: pill.right
                    anchors.leftMargin: 14
                    anchors.right: delBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: title
                    color: theme.text
                    font.pixelSize: 16
                    elide: Text.ElideRight
                }

                Text {
                    id: delBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "✕"
                    font.pixelSize: 16
                    color: delArea.containsMouse ? "#f38ba8" : theme.muted

                    MouseArea {
                        id: delArea
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            backend.removeReminder(index)
                            items.remove(index)
                        }
                    }
                }
            }
        }
    }
}
