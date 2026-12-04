import QtQuick
import QtQuick.Layouts
import ".."

// List entry; click to expand a details card (put Detail/Action items inside).
Rectangle {
    id: root
    property string icon; property string title; property string subtitle
    property bool active: false
    property bool expanded: false
    default property alias details: box.data
    signal clicked()
    width: ListView.view ? ListView.view.width : 300
    height: 40 + (expanded ? box.implicitHeight + 10 : 0)
    radius: 20; clip: true
    color: expanded ? Theme.pill : active ? Theme.fill : "transparent"
    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    readonly property bool lit: active && !expanded

    Item {
        width: parent.width; height: 40
        Text { font.family: Theme.iconFont; id: ic; x: 12; anchors.verticalCenter: parent.verticalCenter; text: root.icon; font.pixelSize: 14; color: root.lit ? Theme.fillText : Theme.text }
        Column {
            anchors { left: ic.right; leftMargin: 10; right: chev.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            Text { width: parent.width; elide: Text.ElideRight; text: root.title; font.family: Theme.font; font.pixelSize: 12; color: root.lit ? Theme.fillText : Theme.text }
            Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: root.subtitle; font.family: Theme.font; font.pixelSize: 10; color: root.lit ? Theme.fillText : Theme.subtext; opacity: root.lit ? 0.7 : 1 }
        }
        Text { font.family: Theme.iconFont; id: chev; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: root.expanded ? "󰅃" : "󰅀"; font.pixelSize: 12; color: root.lit ? Theme.fillText : Theme.subtext }
        MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
    }
    ColumnLayout {
        id: box
        visible: root.expanded
        x: 14; y: 42; width: parent.width - 28; spacing: 6
    }
}
