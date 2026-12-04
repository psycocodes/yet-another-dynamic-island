import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

// Sound page: output + input device pickers, what the mic sends (mic / PC audio / both),
// and per-app volumes. "Open" launches pavucontrol for everything else.
ColumnLayout {
    id: root
    signal back()
    signal openApp()
    spacing: 8

    readonly property string scripts: Events.scripts
    readonly property var nodes: Pipewire.nodes.values
    function cls(n) { return n?.properties?.["media.class"] ?? "" }
    readonly property var outputs: nodes.filter(n => cls(n) === "Audio/Sink" && !n.name.startsWith("island_"))
    readonly property var inputs: nodes.filter(n => cls(n) === "Audio/Source" && !n.name.startsWith("island_"))
    readonly property var apps: nodes.filter(n => cls(n) === "Stream/Output/Audio" && n.audio)
    PwObjectTracker { objects: root.apps.concat(root.outputs, root.inputs) }
    function label(n) { return n.description || n.nickname || n.name }

    property string mixMode: "mic"
    Process { id: mixStatus; command: [root.scripts + "/mixmic.sh", "status"]; stdout: StdioCollector { onStreamFinished: root.mixMode = text.trim() || "mic" } }
    Process { id: mixSet; onExited: mixStatus.running = true }
    function setMix(m) { mixMode = m; mixSet.command = [scripts + "/mixmic.sh", m]; mixSet.running = true }
    onVisibleChanged: if (visible) mixStatus.running = true

    PageHeader {
        Layout.fillWidth: true
        title: "Sound"
        showPower: false; showRefresh: false
        onBack: root.back()
        onOpenApp: root.openApp() // pavucontrol
    }

    component Section: Text {
        Layout.leftMargin: 12; Layout.topMargin: 4
        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.6
    }
    component Choice: Rectangle {
        id: ch
        property string label; property string icon; property bool on: false
        signal picked()
        Layout.fillWidth: true
        implicitHeight: Theme.row; radius: Theme.rCard - 4 // concentric inside the 4 px group inset
        color: "transparent"
        Text { font.family: Theme.iconFont; id: ci; x: 12; anchors.verticalCenter: parent.verticalCenter; text: ch.icon; font.pixelSize: 13; color: Theme.subtext }
        Text { anchors { left: ci.right; leftMargin: 10; right: tick.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: ch.label; elide: Text.ElideRight; textFormat: Text.PlainText
            color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: ch.on ? Font.DemiBold : Font.Normal }
        Text { font.family: Theme.iconFont; id: tick; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            visible: ch.on; text: "󰄬"; font.pixelSize: 13; color: Theme.text }
        MouseArea { id: cm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
    }
    component Group: Rectangle {
        default property alias content: col.data
        Layout.fillWidth: true
        implicitHeight: col.implicitHeight + 8; radius: Theme.rCard
        color: Theme.pill
        ColumnLayout { id: col; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 4 } spacing: 0 }
    }

    RowLayout { // wide page: devices on the left, app volumes on the right
        Layout.fillWidth: true; spacing: Theme.gap
    ColumnLayout {
            id: body
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop; spacing: Theme.tight

            Section { text: "OUTPUT" }
            Group {
                Repeater {
                    model: root.outputs
                    Choice {
                        required property var modelData
                        icon: modelData.name.startsWith("bluez") ? "󰋋" : modelData.name.includes("hdmi") ? "󰡁" : "󰓃"
                        label: root.label(modelData); on: Pipewire.defaultAudioSink === modelData
                        onPicked: Pipewire.preferredDefaultAudioSink = modelData
                    }
                }
            }

            Section { text: "INPUT" }
            Group {
                Repeater {
                    model: root.inputs
                    Choice {
                        required property var modelData
                        icon: modelData.name.startsWith("bluez") ? "󰋎" : "󰍬"
                        label: root.label(modelData)
                        on: root.mixMode === "mic" ? Pipewire.defaultAudioSource === modelData : false
                        // picking a real input switches the mix off first, then selects it
                        onPicked: { root.mixMode = "mic"; Quickshell.execDetached(["sh", "-c", "\"$0\" mic; pactl set-default-source \"$1\"", root.scripts + "/mixmic.sh", modelData.name]) }
                    }
                }
            }

            Section { text: "MICROPHONE SENDS" }
            Rectangle { // segmented: what other apps hear from "the mic"
                id: seg
                Layout.fillWidth: true
                implicitHeight: 32; radius: 16; color: Theme.pill
                readonly property var modes: [["mic", "Mic"], ["device", "PC audio"], ["both", "Mic + PC"]]
                Rectangle {
                    width: seg.width / 3 - 4; height: seg.height - 4; radius: height / 2; y: 2
                    x: 2 + Math.max(0, seg.modes.findIndex(m => m[0] === root.mixMode)) * seg.width / 3
                    color: Theme.fill
                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }
                Row {
                    anchors.fill: parent
                    Repeater {
                        model: seg.modes
                        Item {
                            id: sm
                            required property var modelData
                            width: seg.width / 3; height: seg.height
                            Text { anchors.centerIn: parent; text: sm.modelData[1]
                                color: root.mixMode === sm.modelData[0] ? Theme.fillText : Theme.text
                                font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setMix(sm.modelData[0]) }
                        }
                    }
                }
            }
            Text {
                visible: root.mixMode !== "mic"
                Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; wrapMode: Text.Wrap
                text: "Apps now hear “Island Mic”. In calls, people may hear themselves if their voice plays on this PC."
                color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10
            }

        }
    ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop; spacing: Theme.tight
            Section { text: "APPS" }
            Text {
                visible: root.apps.length === 0; Layout.leftMargin: 12
                text: "Nothing is playing"; color: Qt.alpha(Theme.subtext, 0.6); font.family: Theme.font; font.pixelSize: 11
            }
            Group {
                visible: root.apps.length > 0
                Repeater {
                    model: root.apps.slice(0, 6) // pavucontrol has the rest
                    ColumnLayout {
                        id: app
                        required property var modelData
                        Layout.fillWidth: true; Layout.margins: 8; spacing: 4
                        Text { text: app.modelData.properties["application.name"] || root.label(app.modelData)
                            textFormat: Text.PlainText; elide: Text.ElideRight; Layout.fillWidth: true; Layout.leftMargin: 4
                            color: Theme.text; font.family: Theme.font; font.pixelSize: 11 }
                        SliderPill {
                            Layout.fillWidth: true; implicitHeight: 26
                            icon: app.modelData.audio.muted ? "󰖁" : "󰕾"
                            value: app.modelData.audio.volume
                            onMoved: v => app.modelData.audio.volume = v
                        }
                    }
                }
            }
        }
    }
}
