import QtQuick
import ".."

// Pill look while Hex dictates. Drawn here, not Hex's own visualizer.
Row {
    id: root
    property string state_: "idle"
    readonly property bool rec: state_ === "recording"
    spacing: 10

    Rectangle { // red dot while recording, white while transcribing
        width: 8; height: 8; radius: 4
        anchors.verticalCenter: parent.verticalCenter
        color: root.rec ? Theme.accent : Theme.fill
        SequentialAnimation on opacity {
            running: root.visible; loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: 600 } NumberAnimation { to: 1; duration: 600 }
        }
    }
    Row {
        spacing: 3
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: 14
            Rectangle {
                required property int index
                width: 3; radius: 1.5; color: Theme.fill
                anchors.verticalCenter: parent.verticalCenter
                property real phase: 0
                height: root.rec ? 4 + 11 * Math.abs(Math.sin(phase + index * 0.7)) * (0.5 + 0.5 * Math.sin(phase * 0.37 + index))
                                 : 3 + 3 * (Math.sin(phase * 2 - index * 0.5) > 0.6 ? 1 : 0)
                NumberAnimation on phase {
                    running: root.visible; loops: Animation.Infinite
                    from: 0; to: Math.PI * 20; duration: 9000
                }
            }
        }
    }
    Text {
        text: root.rec ? "Listening" : "Transcribing"
        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12
        anchors.verticalCenter: parent.verticalCenter
    }
}
