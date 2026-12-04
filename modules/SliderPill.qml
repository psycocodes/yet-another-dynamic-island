import QtQuick
import ".."

// Slider: grey track, white fill, icon on the fill. Drag or scroll.
// trailing: optional icon at the right end (like the output picker on the macOS Sound slider).
Rectangle {
    id: root
    property string icon
    property real value: 0 // 0..1
    property real mark: -1  // 0..1: thin tick on the track (e.g. where 100 % volume sits), -1 = none
    property string trailing: ""
    signal moved(real v)
    signal trailingClicked()
    implicitHeight: 34; radius: height / 2; color: Theme.pill; clip: true
    Rectangle {
        width: Math.max(parent.height, parent.width * root.value); height: parent.height; radius: parent.radius
        // past the mark (volume above 100 %) the fill blushes red: beyond the advised range
        color: root.mark > 0 && root.value > root.mark + 0.005 ? Qt.tint(Theme.fill, Qt.rgba(0.88, 0.42, 0.40, 0.6)) : Theme.fill
        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on width { enabled: !ma.pressed; NumberAnimation { duration: 120 } }
    }
    Glyph { width: parent.height; height: parent.height; text: root.icon; size: 13; color: Theme.fillText } // centred in the round end
    MouseArea {
        id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        function set(x) { root.moved(Math.max(0, Math.min(1, x / width))) }
        onPressed: e => set(e.x)
        onPositionChanged: e => { if (pressed) set(e.x) }
        onWheel: e => root.moved(Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    Rectangle { // tick
        visible: root.mark > 0
        x: root.width * root.mark - 1; width: 2; height: root.height * 0.4; radius: 1
        anchors.verticalCenter: parent.verticalCenter
        color: root.value >= root.mark ? Qt.alpha(Theme.fillText, 0.35) : Qt.alpha(Theme.text, 0.35)
    }
    Rectangle { // trailing button sits above the drag area
        visible: root.trailing !== ""
        width: root.height - 6; height: width; radius: width / 2
        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
        color: "transparent"
        Glyph { anchors.fill: parent; text: root.trailing; size: 13; color: root.value > 0.9 ? Theme.fillText : Theme.subtext }
        MouseArea { id: tm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.trailingClicked() }
    }
}
