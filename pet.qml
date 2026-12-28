import QtQuick
import QtQuick.Window

// The pet: a transparent, borderless, always-on-top window. No behaviour:
// click it and a screenshot flow starts (see pet.py / snip.qml).
Window {
    id: win
    title: "Pet"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    width: pet.petSize
    height: pet.petSize
    x: pet.petX
    y: pet.petY
    visible: pet.petShown

    // Where the top of the visible pet is, in this window's coordinates. The
    // dialogue box uses it to sit right above the sprite, ignoring empty
    // (transparent) space around it.
    readonly property bool spriteReady: pet.spriteUrl !== "" && sprite.status === Image.Ready
                                        && sprite.paintedWidth > 0 && sprite.paintedHeight > 0
    readonly property real headX: Math.round(
        pet.spriteUrl === "" || !spriteReady
            ? width / 2
            : sprite.x + (sprite.width - sprite.paintedWidth) / 2 + pet.spriteCenterX * sprite.paintedWidth)
    readonly property real headY: Math.round(
        pet.spriteUrl === ""
            ? leftEar.y + leftEar.height / 2 - leftEar.width * 0.62      // tip of the built-in pet's ears
            : (spriteReady
               ? sprite.y + (sprite.height - sprite.paintedHeight) / 2 + pet.spriteTop * sprite.paintedHeight
               : sprite.y))
    onHeadXChanged: pet.setHead(headX, headY)
    onHeadYChanged: pet.setHead(headX, headY)
    Component.onCompleted: pet.setHead(headX, headY)

    // ---- built-in pet, shown until you pick a sprite in the Sprites tab ----
    Item {
        id: placeholder
        anchors.fill: parent
        visible: pet.spriteUrl === ""

        readonly property color fur: "#89b4fa"
        readonly property color ink: "#1e1e2e"

        Rectangle {   // left ear
            id: leftEar
            width: body.width * 0.22; height: width; radius: width * 0.22
            rotation: 45; color: placeholder.fur
            x: body.x + body.width * 0.22 - width / 2; y: body.y + body.height * 0.06 - height / 2
        }
        Rectangle {   // right ear
            width: body.width * 0.22; height: width; radius: width * 0.22
            rotation: 45; color: placeholder.fur
            x: body.x + body.width * 0.78 - width / 2; y: body.y + body.height * 0.06 - height / 2
        }
        Rectangle {   // body
            id: body
            width: parent.width * 0.80
            height: width * 0.80
            radius: width * 0.38
            color: placeholder.fur
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.10
        }
        Rectangle {   // left eye
            width: body.width * 0.11; height: width * 1.25; radius: width / 2
            color: placeholder.ink
            x: body.x + body.width * 0.27; y: body.y + body.height * 0.34
        }
        Rectangle {   // right eye
            width: body.width * 0.11; height: width * 1.25; radius: width / 2
            color: placeholder.ink
            x: body.x + body.width * 0.62; y: body.y + body.height * 0.34
        }
        Rectangle {   // left cheek
            width: body.width * 0.12; height: width * 0.7; radius: height / 2
            color: "#f38ba8"; opacity: 0.55
            x: body.x + body.width * 0.15; y: body.y + body.height * 0.55
        }
        Rectangle {   // right cheek
            width: body.width * 0.12; height: width * 0.7; radius: height / 2
            color: "#f38ba8"; opacity: 0.55
            x: body.x + body.width * 0.73; y: body.y + body.height * 0.55
        }
    }

    // ---- the chosen sprite (PNG, GIF, JPG, WebP) ---------------------------
    AnimatedImage {
        id: sprite
        anchors.fill: parent
        anchors.margins: 8
        visible: pet.spriteUrl !== ""
        source: pet.spriteUrl
        fillMode: Image.PreserveAspectFit
        cache: false
        playing: true
        // crisp edges for small pixel-art sprites
        smooth: implicitWidth > 160
    }

    // ---- click = start a screenshot ----------------------------------------
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: pet.capture()
    }

    // ---- tiny confirmation after a capture -----------------------------------
    Rectangle {
        id: noticePill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        width: Math.min(noticeText.implicitWidth + 28, parent.width - 8)
        height: 30
        radius: 15
        color: "#313244"
        border.width: 1
        border.color: "#585b70"
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160 } }

        Text {
            id: noticeText
            anchors.centerIn: parent
            width: parent.width - 20
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            color: "#cdd6f4"
            font.pixelSize: 12
        }
        Timer {
            id: noticeTimer
            interval: 1500
            onTriggered: noticePill.opacity = 0
        }
    }

    Connections {
        target: pet
        function onNotice(message) {
            noticeText.text = message
            noticePill.opacity = 1
            noticeTimer.restart()
        }
    }
}
