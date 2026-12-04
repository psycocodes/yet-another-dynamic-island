import QtQuick
import QtQuick.Shapes
import ".."

// Slim tile: circle = toggle, rest = open the page/settings.
// level >= 0 draws an iOS Batteries-style ring around the circle (battery or Wi-Fi signal), in levelColor.
Rectangle {
    id: root
    property string icon; property string title; property string subtitle
    property bool active: false
    property int level: -1             // 0..100, -1 = no ring
    property color levelColor: Theme.subtext
    signal toggled()
    signal opened()
    readonly property bool ring: level >= 0
    implicitHeight: 48; radius: height / 2
    color: Theme.pill
    Behavior on color { ColorAnimation { duration: 120 } }
    MouseArea { id: body; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.opened() }

    Item {
        id: badge
        width: 40; height: 40
        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
        Shape { // iOS Batteries-style ring: crisp 3px stroke, round caps, clean gap
            id: ringShape
            anchors.fill: parent
            visible: root.ring
            preferredRendererType: Shape.CurveRenderer
            readonly property real frac: Math.max(0.02, Math.min(1, root.level / 100))
            ShapePath {
                fillColor: "transparent"; strokeWidth: 3.0
                strokeColor: Qt.rgba(root.levelColor.r, root.levelColor.g, root.levelColor.b, 0.22)
                PathAngleArc { centerX: 20; centerY: 20; radiusX: 18.0; radiusY: 18.0; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                fillColor: "transparent"; strokeWidth: 3.0; capStyle: ShapePath.RoundCap
                strokeColor: root.levelColor
                PathAngleArc {
                    centerX: 20; centerY: 20; radiusX: 18.0; radiusY: 18.0; startAngle: -90
                    sweepAngle: 360 * ringShape.frac
                    Behavior on sweepAngle { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                }
            }
        }
        Rectangle {
            readonly property int size: root.ring ? 28 : 36
            width: size; height: size; radius: size / 2
            anchors.centerIn: parent
            color: root.active ? Theme.fill : Theme.pillHover
            Behavior on color { ColorAnimation { duration: 150 } }
            Glyph {
                anchors.fill: parent; text: root.icon; size: root.ring ? 14 : 15
                color: root.active ? Theme.fillText : Theme.text
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
        }
    }
    Column {
        anchors { left: badge.right; leftMargin: 8; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 1
        Text { text: root.title; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; width: parent.width }
        Text { text: root.subtitle; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
    }
}
