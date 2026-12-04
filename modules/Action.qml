import QtQuick
import QtQuick.Layouts
import ".."

// Small pill button in a details card. danger = red text (Forget/Remove).
Rectangle {
    id: root
    property string text
    property bool primary: false
    property bool danger: false
    signal clicked()
    Layout.fillWidth: true
    implicitHeight: 30; radius: Theme.rCtl
    color: primary ? Theme.fill : Theme.bg
    Text { anchors.centerIn: parent; text: root.text; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
        color: root.primary ? Theme.fillText : root.danger ? Theme.accent : Theme.text }
    MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
