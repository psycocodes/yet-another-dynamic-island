import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import ".."

ColumnLayout {
    id: root
    signal closeRequested()
    spacing: 10

    // ---- data ----
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btDevice: Bluetooth.devices.values.find(d => d.connected) ?? null

    property string wifiName: ""
    property bool wifiOn: false
    property int wifiSignal: -1
    property real brightness: 0

    function sh(cmd) { runner.command = ["sh", "-c", cmd]; runner.running = true }
    function open(cmd) { root.closeRequested(); Quickshell.execDetached(["sh", "-c", cmd]) }
    Process { id: runner; onExited: refresh.restart() }

    Process {
        id: poll
        // one value per line, always (echo "$(...)"), so an empty field can't shift the ones after it
        command: ["sh", "-c", "echo \"$(nmcli radio wifi)\"; echo \"$(nmcli -t -f TYPE,NAME con show --active | grep '^802-11-wireless:' | head -1 | cut -d: -f2-)\"; echo \"$(nmcli -t -f ACTIVE,SIGNAL dev wifi list --rescan no | sed -n 's/^yes://p' | head -1)\"; echo \"$(brightnessctl -m | cut -d, -f4)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                root.wifiOn = l[0] === "enabled"
                root.wifiName = l[1] || ""
                root.wifiSignal = l[2] !== "" && !isNaN(parseInt(l[2])) ? parseInt(l[2]) : -1
                root.brightness = parseInt(l[3]) / 100 || 0
            }
        }
    }
    Timer { id: refresh; interval: 300; onTriggered: poll.running = true }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: poll.running = true }


    readonly property bool wide: page === "calendar" || page === "shelf" || page === "audio" // these lay out sideways, so the island widens
    property string page: "main" // main | wifi | bt | android | calendar | power | audio | shelf
    onVisibleChanged: if (!visible) page = "main"

    ColumnLayout {
        visible: root.page === "main"
        Layout.fillWidth: true; spacing: 10
        // ---- header: [calendar badge + next event] (tap = calendar) ........ time · power ----
        SystemClock { id: clock; precision: SystemClock.Minutes }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 40; radius: 12
                color: "transparent"
                Behavior on color { ColorAnimation { duration: 120 } }
                Column { // Apple-style date mark: red day number over the month, no tile
                    id: badge
                    width: 34
                    anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter; verticalCenterOffset: 2 } // optical centre vs the event text + time
                    spacing: 0
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(clock.date, "d"); height: 20; verticalAlignment: Text.AlignBottom
                        color: "#e06c66"; font.family: Theme.font; font.pixelSize: 19; font.weight: Font.DemiBold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(clock.date, "MMM").toUpperCase()
                        color: Theme.text; font.family: Theme.font; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.6 }
                }
                Column { // next event: today's, else tomorrow's first
                    readonly property var ev: Cal.next ?? Cal.tomorrow[0] ?? null
                    readonly property bool tmrw: !Cal.next && !!Cal.tomorrow[0]
                    anchors { left: badge.right; leftMargin: 4; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                        text: parent.ev ? parent.ev.title : Cal.calendars ? "Nothing coming up" : "Add calendars"
                        color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { width: parent.width; elide: Text.ElideRight
                        text: !parent.ev ? Qt.formatDate(clock.date, "dddd d MMMM")
                            : (parent.tmrw ? "Tomorrow · " : "") + (parent.ev.allDay ? "All-day" : parent.ev.start + " – " + parent.ev.end)
                        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10 }
                }
                MouseArea { id: hm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "calendar" }
            }
            Text { text: Qt.formatDateTime(clock.date, "HH:mm"); color: Theme.text; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold }
            IconButton { icon: "󰐥"; size: 32; iconSize: 14; tint: "#e06c66"; Layout.rightMargin: 2; onClicked: root.page = "power" } // power menu
        }

        // ---- connectivity (moved here from waybar) ----
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            WidePill {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                icon: root.wifiOn ? "󰤨" : "󰤭"; title: "Wi-Fi"
                subtitle: !root.wifiOn ? "Off" : (root.wifiName || "Not connected")
                level: root.wifiOn && root.wifiName ? root.wifiSignal : -1
                levelColor: "#0a84ff" // signal strength, in macOS Wi-Fi blue
                active: root.wifiOn
                onToggled: root.sh("nmcli radio wifi " + (root.wifiOn ? "off" : "on"))
                onOpened: root.page = "wifi"
            }
            WidePill {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                icon: root.adapter?.enabled ? "󰂯" : "󰂲"; title: "Bluetooth"
                subtitle: !root.adapter?.enabled ? "Off" : !root.btDevice ? "On"
                    : (root.btDevice.batteryAvailable ? Math.round(root.btDevice.battery * 100) + "% · " : "") + root.btDevice.name
                level: root.btDevice?.batteryAvailable ? Math.round(root.btDevice.battery * 100) : -1
                levelColor: level <= 20 ? "#ff453a" : "#aeaeb2" // battery: red low, crisp Apple grey default
                active: root.adapter?.enabled ?? false
                onToggled: root.sh("~/.config/waybar/scripts/bt-toggle.sh")
                onOpened: root.page = "bt"
            }
        }

        // ---- shelf | phone ----
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            WidePill {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                icon: "󰉋"; title: "Shelf"
                subtitle: pins.count > 0 ? pins.count + " pinned" : "Recent files"
                active: pins.count > 0
                onToggled: root.page = "shelf"
                onOpened: root.page = "shelf"
                FileView { // pinned count for the subtitle
                    id: pins
                    property int count: 0
                    onLoaded: count = text().split("\n").filter(l => l.trim()).length
                    onLoadFailed: count = 0
                    path: Quickshell.env("HOME") + "/.local/share/island/pinned.txt"
                    watchChanges: true; onFileChanged: reload()
                }
            }
            WidePill {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                icon: "󰀲"; title: "Android"
                subtitle: !Phone.id ? "Not paired" : !Phone.reachable ? "Disconnected"
                    : (Phone.battery >= 0 ? Phone.battery + "%" + (Phone.charging ? " charging" : "") : "Connected") + (Phone.network ? " · " + Phone.network : "")
                level: Phone.battery
                levelColor: Phone.charging ? "#30d158" : Phone.battery <= 20 ? "#ff453a" : "#aeaeb2" // green charging, red low, crisp grey
                active: Phone.reachable
                onToggled: root.page = "android"
                onOpened: root.page = "android"
            }
        }
        MediaCard { Layout.fillWidth: true; visible: !!Media.title } // only while something is loaded

        TasksCard { Layout.fillWidth: true }

        // ---- sliders with their toggle beside them ----
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            SliderPill {
                Layout.fillWidth: true
                icon: root.sink?.audio?.muted ? "󰖁" : "󰕾"
                trailing: "󰅂"
                onTrailingClicked: root.page = "audio"
                // full width = 150 % (PipeWire can boost past 100 %); the tick marks 100 %
                readonly property real maxVol: 1.5
                value: (root.sink?.audio?.volume ?? 0) / maxVol
                mark: 1 / maxVol
                onMoved: v => { if (root.sink) root.sink.audio.volume = v * maxVol }
            }
            RoundToggle {
                icon: root.source?.audio?.muted ? "󰍭" : "󰍬"; active: !(root.source?.audio?.muted ?? true)
                onClicked: if (root.source) root.source.audio.muted = !root.source.audio.muted
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            SliderPill {
                Layout.fillWidth: true
                icon: "󰃠"; value: root.brightness
                onMoved: v => { root.brightness = v; root.sh("brightnessctl -q set " + Math.max(1, Math.round(v * 100)) + "%") }
            }
            RoundToggle {
                icon: "󰌪"; active: Sys.powerSaver; activeColor: "#b8952f" // same yellow as the power-saver battery
                onClicked: Sys.setPowerSaver(!Sys.powerSaver)
            }
        }

    }

    WifiPage {
        visible: root.page === "wifi"; Layout.fillWidth: true
        wifiOn: root.wifiOn
        onBack: root.page = "main"; onChanged: refresh.restart()
        onOpenApp: root.open("pidof nmgui || nmgui")
    }
    function scrollShelf(pillY, delta) { shelfPage.scrollAt(shelfPage.mapFromItem(root.parent, 0, pillY).y, delta) }

    ShelfPage {
        id: shelfPage
        visible: root.page === "shelf"; Layout.fillWidth: true
        onBack: root.page = "main"
    }
    AudioPage {
        visible: root.page === "audio"; Layout.fillWidth: true
        onBack: root.page = "main"
        onOpenApp: root.open("pavucontrol")
    }
    PowerPage {
        visible: root.page === "power"; Layout.fillWidth: true
        onBack: root.page = "main"
        onDone: root.closeRequested()
    }
    AndroidPage {
        visible: root.page === "android"; Layout.fillWidth: true
        onBack: root.page = "main"
        onOpenApp: root.open("kdeconnect-app")
    }
    CalendarPage {
        visible: root.page === "calendar"; Layout.fillWidth: true
        onBack: root.page = "main"
        onOpenApp: root.open("xdg-open https://calendar.google.com")
    }
    BtPage {
        visible: root.page === "bt"; Layout.fillWidth: true
        onBack: root.page = "main"
        onOpenApp: root.open("pidof blueberry || blueberry")
    }
}
