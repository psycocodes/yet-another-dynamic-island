import QtQuick
import Quickshell
import Quickshell.Widgets
import ".."

// Idle pill content: one row whose width sizes the pill (the more there is, the wider it grows).
// [cover] time [title peek] [privacy · low battery · phone low · day ended]
// Like the iPhone island it carries only live activity and things that need attention; steady
// state (power saver, connectivity) lives in waybar / the control center. Title peeks on track change or hover.
Item {
    id: root
    property bool hovered: false
    readonly property bool media: Media.player !== null && Media.playing
    readonly property bool peek: media && (Media.announce || hovered)
    implicitHeight: 27
    implicitWidth: row.implicitWidth + 32

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        // every status glyph: bold like the original mic indicator, 13 px, box hugs the drawn shape
        // +1 px: line-box centre sits above the digits' optical centre (measured), so icons rode high
        component Ind: Glyph { anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1; size: 13; weight: Font.Bold; width: Math.ceil(ink.width) + 2; height: 15 }

        ClippingRectangle { // cover art: small disc that turns slowly, like a record
            id: disc
            visible: root.media
            width: 14; height: 14; radius: 7
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.pill
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(48, 48) }
            Text { font.family: Theme.iconFont; anchors.centerIn: parent; visible: !Media.art; text: "󰝚"; font.pixelSize: 9; color: Theme.text }
            RotationAnimation on rotation {
                running: root.media; loops: Animation.Infinite; from: 0; to: 360; duration: 16000
                onStopped: disc.rotation = 0
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
        }
        Text {
            visible: root.peek
            width: Math.min(200, implicitWidth)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText; elide: Text.ElideRight
            text: Media.title + (Media.artist ? "  ·  " + Media.artist : "")
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12
        }
        PrivacyIcons { anchors.verticalCenter: parent.verticalCenter }
        // default output: nothing for the speakers, otherwise wired headphones / Bluetooth (A2DP or call mode) / HDMI
        Ind {
            readonly property string glyphs: ({ wired: "", bt: "󰂰", "bt-call": "󰂰", hdmi: "󰍹" })[Sys.audioKind] ?? ""
            visible: glyphs !== ""; text: glyphs; size: 13; weight: Font.Normal
        }
        Ind { visible: Sys.lowBattery; text: "󰂃"; color: "#ff453a" }   // low battery (not charging, ≤20%)
        Ind { visible: Phone.battery >= 0 && Phone.battery <= 20 && !Phone.charging; text: "󰄜"; size: 12; anchors.verticalCenterOffset: 1; color: "#ff453a" } // phone battery low; nudged down to sit level with the clock digits
        Ind { visible: Tasks.dayEnded; text: "󰽥"; color: Theme.accent; rotation: -30 } // day ended, nothing written today; static, any looping animation repaints the whole window every frame
    }
}
