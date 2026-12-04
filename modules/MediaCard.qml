import QtQuick
import Quickshell.Widgets
import ".."

// Compact now-playing tile (half width, pill height): art, title/artist, play + next,
// with a hairline progress bar along the bottom. Hidden by the parent when nothing plays.
ClippingRectangle {
    id: root
    readonly property var p: Media.player
    implicitHeight: 48
    radius: 24
    color: Theme.pill

    ClippingRectangle {
        id: cover
        width: 38; height: 38; radius: 19
        anchors { left: parent.left; leftMargin: 5; verticalCenter: parent.verticalCenter }
        color: Theme.pillHover
        Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(96, 96) }
        Text { font.family: Theme.iconFont; anchors.centerIn: parent; visible: !Media.art; text: "󰝚"; color: Theme.text; font.pixelSize: 14 }
        RotationAnimation on rotation { // spins slowly like a record while playing
            running: Media.playing; loops: Animation.Infinite; from: 0; to: 360; duration: 12000
            onStopped: cover.rotation = 0
        }
    }
    Column {
        anchors { left: cover.right; leftMargin: 8; right: controls.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: Media.title
            color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: Media.artist
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10 }
    }
    Row {
        id: controls
        spacing: 6
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        component Btn: IconButton { signal hit(); onClicked: hit(); size: 28; iconSize: 13; base: Theme.pillHover }
        Btn { icon: Media.playing ? "󰏤" : "󰐊"; onHit: root.p?.togglePlaying() }
        Btn { icon: "󰒭"; onHit: root.p?.next() }
    }
    Rectangle { // hairline progress
        visible: (root.p?.lengthSupported ?? false) && root.p.length > 0
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 18 }
        height: 2; radius: 1
        width: (parent.width - 36) * Math.min(1, (root.p?.position ?? 0) / Math.max(1, root.p?.length ?? 1))
        color: Theme.subtext
        Behavior on width { NumberAnimation { duration: 900 } }
    }
}
