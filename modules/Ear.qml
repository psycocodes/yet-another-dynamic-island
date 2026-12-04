import QtQuick
import QtQuick.Shapes
import ".."

// Small concave curve where the island meets the top edge (Mac-notch style).
Shape {
    property bool mirrored: false
    readonly property real r: 8
    width: r; height: r; y: 0
    transform: Scale { origin.x: r / 2; xScale: mirrored ? -1 : 1 }
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: Theme.bg; strokeWidth: -1
        startX: 0; startY: 0
        PathLine { x: r; y: 0 }
        PathLine { x: r; y: r }
        PathArc { x: 0; y: 0; radiusX: r; radiusY: r; direction: PathArc.Counterclockwise }
    }
}
