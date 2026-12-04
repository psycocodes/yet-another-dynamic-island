import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import ".."

// Pop-out for calls and KDE Connect shares. Reads Events.notice; buttons call Events.act().
// Calls follow the iPhone/macOS incoming-call banner: monochrome avatar, name over source, flat red
// reject (phone) / silence + open (Discord) circles. Entrance = blur-in + spring.
Item {
    id: root
    readonly property var n: Events.notice
    readonly property bool call: n?.kind === "call"
    implicitHeight: call ? 76 : 64

    readonly property color red: Theme.danger   // themed, muted red / green (see Theme.qml)
    readonly property color green: Theme.success
    // action -> [icon, colour, icon rotation]
    readonly property var looks: ({
        sms:    ["󰍡", Theme.pillHover, 0],
        reject: ["󰏲", red, 135],    // handset turned down, like iOS "phone.down"
        silence: ["󰂛", red, 0],
        focus:  ["", "#4f5bd5", 0], // Discord blurple, drawn as a gradient below
        open:   ["󰏌", Theme.fill, 0],
        folder: ["󰉋", Theme.pillHover, 0],
        copy:   ["󰆏", Theme.pillHover, 0],
        edit:   ["󰏫", Theme.pillHover, 0],
        phone:  ["󰀲", Theme.pillHover, 0]
    })

    function initials(s) {
        const w = String(s).replace(/[^\p{L}\p{N} ]/gu, "").trim().split(/\s+/).filter(x => x)
        return w.length ? (w[0][0] + (w.length > 1 ? w[w.length - 1][0] : "")).toUpperCase() : ""
    }

    // entrance: whole body un-blurs and settles; avatar slides in, buttons pop in one after another
    property real blurAmt: 0
    onNChanged: if (n) enter.restart()
    ParallelAnimation {
        id: enter
        NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: body; property: "scale"; from: 0.9; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
        NumberAnimation { target: root; property: "blurAmt"; from: 1; to: 0; duration: 380; easing.type: Easing.OutCubic }
        NumberAnimation { target: avatar; property: "anchors.leftMargin"; from: -20; to: 15; duration: 560; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    }

    Item {
        id: body
        anchors.fill: parent
        layer.enabled: root.blurAmt > 0
        layer.effect: MultiEffect { blurEnabled: true; blur: root.blurAmt; blurMax: 24; autoPaddingEnabled: false }

        // avatar: sender image if the app sent one, else a monochrome Contacts-style sphere
        Item {
            id: avatar
            readonly property int size: root.call ? 46 : 40
            width: size; height: size
            anchors { left: parent.left; leftMargin: 15; verticalCenter: parent.verticalCenter }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: root.call ? Qt.tint(Theme.pillHover, Qt.alpha(Theme.text, 0.2)) : Theme.pill }
                    GradientStop { position: 1; color: root.call ? Theme.pillHover : Theme.pill }
                }
            }
            readonly property string mono: root.call ? root.initials(root.n?.title ?? "") : ""
            Text {
                anchors.centerIn: parent
                visible: !pic.visible
                text: avatar.mono || (root.n?.icon ?? "")
                font.family: Theme.font; font.weight: Font.DemiBold
                font.pixelSize: avatar.mono ? 17 : 18
                color: Theme.text
            }
            ClippingRectangle {
                id: pic
                anchors.fill: parent; radius: root.call ? width / 2 : 10 // thumbnails (screenshots) are squircles
                color: "transparent"
                visible: img.status === Image.Ready
                Image { id: img; anchors.fill: parent; source: root.n?.image ?? ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(128, 128) }
            }
            Rectangle { // tiny source badge (Discord / phone), like the iOS app badge
                visible: root.call && root.n?.source !== "discord"
                width: 18; height: 18; radius: 9
                anchors { right: parent.right; bottom: parent.bottom; margins: -2 }
                color: Theme.bg
                Glyph { anchors.fill: parent; text: root.n?.icon ?? ""; size: 11; color: Theme.text }
            }
        }

        Column {
            anchors { left: avatar.right; leftMargin: 12; right: buttons.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 1
            Text {
                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                text: root.call ? (root.n?.title ?? "") : (root.n?.subtitle ?? "")
                color: root.call ? Theme.text : Theme.subtext
                font.family: Theme.font; font.pixelSize: root.call ? 15 : 11; font.weight: root.call ? Font.DemiBold : Font.Normal
            }
            Text {
                width: parent.width; elide: root.call ? Text.ElideRight : Text.ElideMiddle; textFormat: Text.PlainText
                text: root.call ? (root.n?.subtitle ?? "") : (root.n?.title ?? "")
                color: root.call ? Theme.subtext : Theme.text
                font.family: Theme.font; font.pixelSize: root.call ? 12 : 14; font.weight: root.call ? Font.Normal : Font.DemiBold
            }
        }

        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: 15; verticalCenter: parent.verticalCenter }
            spacing: root.call ? 12 : 8
            Repeater {
                model: root.n?.actions ?? []
                Item {
                    id: b
                    required property string modelData
                    required property int index
                    readonly property var look: root.looks[modelData] ?? ["?", Theme.pill, 0]
                    readonly property bool sphere: root.call
                    readonly property bool blue: modelData === "focus"
                    readonly property bool tone: modelData === "reject" || modelData === "silence" || modelData === "focus" // saturated fills need a light glyph
                    width: root.call ? 40 : 32; height: width
                    scale: 0

                    Item {
                        id: ball
                        anchors.fill: parent
                        Rectangle {
                            anchors.fill: parent; radius: width / 2; color: b.look[1]
                            gradient: b.blue ? blueGrad : null
                            Gradient { id: blueGrad
                                GradientStop { position: 0; color: "#6673ee" }
                                GradientStop { position: 1; color: "#3d49b8" } }
                        }
                        Image { // Discord's Clyde mark on its own (no icon-font glyph has it without the chat bubble)
                            visible: b.blue
                            anchors.centerIn: parent; width: 24; height: 24
                            source: Qt.resolvedUrl("../assets/discord.svg"); sourceSize: Qt.size(96, 96)
                            layer.enabled: true
                            layer.effect: MultiEffect { colorization: 1; colorizationColor: Qt.rgba(1, 1, 1, 0.95) }
                        }
                        Text { font.family: Theme.iconFont;
                            visible: !b.blue
                            id: glyph
                            anchors.centerIn: parent
                            text: b.look[0]; rotation: b.look[2]
                            font.pixelSize: root.call ? 19 : 14
                            color: b.look[1] === Theme.fill ? Theme.fillText : b.tone ? Qt.rgba(1, 1, 1, 0.9) : Theme.text
                        }
                        Rectangle { // subtle 3D: lit from above (top highlight -> bottom inner shade) + hairline rim
                                                        anchors.fill: parent; radius: width / 2
                            border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.16)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.0) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.14) }
                            }
                        }
                        Rectangle { // press sheen
                            anchors.fill: parent; radius: width / 2
                            color: "#ffffff"; opacity: m.pressed ? 0.14 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }
                    }
                    Rectangle { // "opens Discord" badge, like an app-icon notification badge
                        visible: b.blue; z: 2
                        width: 16; height: 16; radius: 8; color: Theme.bg
                        anchors { right: parent.right; bottom: parent.bottom; margins: -3 }
                        Text { anchors.centerIn: parent; text: "↗"; color: Theme.text
                            font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Bold }
                    }
                    MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Events.act(b.modelData) }
                    states: State { name: "press"; when: m.pressed; PropertyChanges { b.scale: 0.88 } }
                    transitions: Transition { NumberAnimation { property: "scale"; duration: 120 } }
                    SequentialAnimation { // staggered spring pop-in
                        running: true
                        PauseAnimation { duration: 160 + b.index * 90 }
                        NumberAnimation { target: b; property: "scale"; from: 0; to: 1; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    }
                }
            }
        }
    }

    // click anywhere else on a toast to dismiss it
    MouseArea { anchors.fill: parent; z: -1; enabled: !root.call; onClicked: Events.dismiss() }
}
