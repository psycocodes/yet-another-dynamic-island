import QtQuick
import ".."

// Round on/off button (mic, power saver): an IconButton that fills when active.
IconButton {
    property bool active: false
    property color activeColor: Theme.fill
    hot: active; hotColor: activeColor
    size: 34; iconSize: 14
}
