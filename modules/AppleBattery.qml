import QtQuick
import ".."

// iOS-style battery: rounded inset fill, attached nub, colour shows state.
Item {
    id: root
    property int percent: 0
    property bool charging: false
    property bool powerSaver: false
    property string prefixIcon: ""
    signal clicked()

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    readonly property int pct: Math.max(0, Math.min(100, percent))
    // yellow = power saver (wins, like iOS Low Power Mode), green = charging, red = low, grey = default
    readonly property color fillColor: powerSaver ? "#b8952f" : charging ? "#3e8b52" : pct <= 20 ? "#c4413b" : "#636366"

    Row {
        id: row
        spacing: 4

        Text {
            visible: root.prefixIcon !== ""
            text: root.prefixIcon
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13
            anchors.verticalCenter: parent.verticalCenter
        }

        Row {
            spacing: 1
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: body
                width: 27; height: 13; radius: 4
                color: Qt.rgba(1, 1, 1, 0.14)
                anchors.verticalCenter: parent.verticalCenter

                Rectangle { // inset fill, rounded on both ends even when nearly empty
                    readonly property real inner: body.width - 3
                    x: 1.5; y: 1.5; height: body.height - 3; radius: 2.5
                    width: root.pct === 0 ? 0 : Math.max(radius * 2, inner * root.pct / 100)
                    color: root.fillColor
                    Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.pct
                    color: "#f2f2f7"; font.family: Theme.font; font.pixelSize: 9; font.weight: Font.Bold
                }
            }

            Rectangle { // terminal nub, touching the body
                width: 2; height: 5; radius: 1
                color: Qt.rgba(1, 1, 1, 0.28)
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: root.prefixIcon !== ""
        onClicked: root.clicked()
    }
}
