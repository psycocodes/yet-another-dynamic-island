import QtQuick
import ".."

// Screenshot picker (macOS ⌘⇧5 style): Region · Window · Screen · All, plus "edit after".
// Keys: 1-4 pick, Enter = Region, E toggles edit, Esc closes. Print again = full screen (handled in Island).
Item {
    id: root
    signal chosen(string mode, bool edit)
    signal cancelled()
    property bool edit: false
    implicitHeight: 76
    focus: visible
    readonly property var modes: [["region", "󰩭", "Region"], ["window", "󰖯", "Window"], ["screen", "󰍹", "Screen"], ["all", "󰍺", "All"]]

    Keys.onPressed: e => {
        const i = ["1", "2", "3", "4"].indexOf(e.text)
        if (i >= 0) root.chosen(modes[i][0], edit)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.chosen("region", edit)
        else if (e.text.toLowerCase() === "e") edit = !edit
        else if (e.key === Qt.Key_Escape) root.cancelled()
        else return
        e.accepted = true
    }
    onVisibleChanged: if (visible) forceActiveFocus()

    Row {
        anchors.centerIn: parent
        spacing: 6
        Repeater {
            model: root.modes
            Rectangle {
                id: b
                required property var modelData
                required property int index
                width: 62; height: 56; radius: 16 // concentric with the 26 px island corner
                color: Theme.pill
                Behavior on color { ColorAnimation { duration: 100 } }
                scale: m.pressed ? 0.94 : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
                Column {
                    anchors.centerIn: parent; spacing: 4
                    Text { font.family: Theme.iconFont; anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData[1]; font.pixelSize: 19; color: Theme.text }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: b.modelData[2]
                        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Medium }
                }
                MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.chosen(b.modelData[0], root.edit) }
            }
        }
        Rectangle { width: 1; height: 36; anchors.verticalCenter: parent.verticalCenter; color: Qt.rgba(1, 1, 1, 0.1) }
        Rectangle { // edit-after toggle (annotate in satty / swappy)
            width: 62; height: 56; radius: 16
            anchors.verticalCenter: parent.verticalCenter
            color: root.edit ? Theme.fill : Theme.pill
            Behavior on color { ColorAnimation { duration: 100 } }
            Column {
                anchors.centerIn: parent; spacing: 4
                Text { font.family: Theme.iconFont; anchors.horizontalCenter: parent.horizontalCenter; text: "󰏫"; font.pixelSize: 19; color: root.edit ? Theme.fillText : Theme.text }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Edit"
                    color: root.edit ? Theme.fillText : Theme.subtext; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Medium }
            }
            MouseArea { id: em; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.edit = !root.edit }
        }
    }
}
