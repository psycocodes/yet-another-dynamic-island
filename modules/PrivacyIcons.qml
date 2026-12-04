import QtQuick
import ".."

// Compact green privacy indicators inside the island pill:
// mic (live / muted system-wide), camera (live / muted system-wide), and screen share.
// Same size/weight as the other idle-pill status glyphs (13 px bold, ink-centred).
Row {
    id: root
    readonly property color green: "#a6e3a1"
    readonly property color greenOff: "#5e8a5b" // muted system-wide: same green, darker, so "valid but off" reads at a glance
    spacing: 5
    visible: Privacy.anyActive
    Glyph { visible: Privacy.micUsing; text: Privacy.micMuted ? "󰍭" : "󰍬"; size: 13; weight: Font.Bold; width: Math.ceil(ink.width) + 2; height: 15; color: Privacy.micMuted ? root.greenOff : root.green; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1 }
    Glyph { visible: Privacy.cameraUsing; text: Privacy.cameraMuted ? "󰖠" : "󰕧"; size: 13; weight: Font.Bold; width: Math.ceil(ink.width) + 2; height: 15; color: Privacy.cameraMuted ? root.greenOff : root.green; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1 }
    Glyph { visible: Privacy.screenSharing; text: "󰹑"; size: 13; weight: Font.Bold; width: Math.ceil(ink.width) + 2; height: 15; color: root.green; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1 }
}
