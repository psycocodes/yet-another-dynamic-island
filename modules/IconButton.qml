import QtQuick
import ".."

// The one icon button: filled circle, centred glyph, hover + press feedback.
// base = resting fill (Theme.pill on the island background, Theme.pillHover inside a card);
// hot = selected (inverted); tint = coloured variant (e.g. red power).
Rectangle {
    id: root
    property string icon
    property bool hot: false
    property color hotColor: Theme.fill // fill when hot (e.g. yellow for power saver)
    property color tint: "transparent"
    property color base: Theme.pill
    property int size: Theme.btn
    property int iconSize: 13
    signal clicked()
    readonly property bool tinted: tint.a > 0
    implicitWidth: size; implicitHeight: size; radius: size / 2
    color: hot ? hotColor
         : tinted ? Qt.alpha(tint, 0.2)
         : base
    Behavior on color { ColorAnimation { duration: 120 } }
    scale: m.pressed ? 0.9 : 1
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Glyph {
        anchors.fill: parent
        text: root.icon; size: root.iconSize
        color: root.hot ? Theme.fillText : root.tinted ? root.tint : Theme.text
    }
    MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
