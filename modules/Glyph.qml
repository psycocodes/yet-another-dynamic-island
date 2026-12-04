import QtQuick
import ".."

// An icon centred by its ink, not its font line box. Nerd Font glyphs sit at different heights
// inside the line, so plain anchors.centerIn leaves them visibly off-centre (e.g. the mic).
Item {
    id: g
    property string text
    property int size: 14
    property int weight: Font.Normal
    property color color: Theme.text
    implicitWidth: size; implicitHeight: size
    FontMetrics { id: fm; font.family: Theme.iconFont; font.pixelSize: g.size; font.weight: g.weight }
    readonly property rect ink: fm.tightBoundingRect(text)
    Text {
        text: g.text
        font.family: Theme.iconFont; font.pixelSize: g.size; font.weight: g.weight
        color: g.color
        // baseline sits at y + ascent; ink.x/ink.y are offsets of the drawn shape from the origin/baseline
        x: (g.width - g.ink.width) / 2 - g.ink.x
        y: (g.height - g.ink.height) / 2 - fm.ascent - g.ink.y
    }
}
