import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import ".."

ColumnLayout {
    id: root
    signal back()
    signal openApp()
    spacing: 8
    readonly property var adapter: Bluetooth.defaultAdapter
    property string selected: "" // address whose details card is open
    function rescan() { if (!adapter?.enabled) return; adapter.discovering = false; Qt.callLater(() => adapter.discovering = true) }
    // scan only while this page is open
    onVisibleChanged: { selected = ""; if (adapter && adapter.enabled) adapter.discovering = visible }

    PageHeader {
        Layout.fillWidth: true; title: "Bluetooth"
        on: root.adapter?.enabled ?? false
        busy: root.adapter?.discovering ?? false
        onBack: root.back(); onOpenApp: root.openApp(); onRefresh: root.rescan()
        onToggle: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 260)
        visible: root.adapter?.enabled ?? false
        clip: true; spacing: 2
        // connected first, then paired, then the rest; unnamed devices hidden
        model: [...Bluetooth.devices.values].filter(d => d.name && !/^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$/i.test(d.name))
            .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
        delegate: ListRow {
            required property var modelData
            readonly property var d: modelData
            icon: d.icon?.includes("audio") || d.icon?.includes("headset") ? "󰋋" : d.icon?.includes("phone") ? "󰄜" : d.icon?.includes("input") ? "󰌌" : "󰂯"
            title: d.name
            subtitle: d.state === BluetoothDeviceState.Connecting ? "Connecting…"
                : d.connected ? "Connected" + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")
                : d.pairing ? "Pairing…" : d.paired ? "Paired" : "Tap to pair"
            active: d.connected
            expanded: root.selected === d.address
            onClicked: root.selected = expanded ? "" : d.address

            Detail { label: "Address"; value: d.address }
            Detail { label: "Battery"; value: d.batteryAvailable ? Math.round(d.battery * 100) + "%" : "" }
            Detail { label: "Paired"; value: d.paired ? "Yes" : "No" }
            Detail { label: "Trusted"; value: d.trusted ? "Yes" : "No" }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Action {
                    primary: true
                    text: d.connected ? "Disconnect" : d.paired ? "Connect" : "Pair"
                    onClicked: d.connected ? d.disconnect() : d.paired ? d.connect() : (d.trusted = true, d.pair())
                }
                Action { visible: d.paired; text: d.trusted ? "Untrust" : "Trust"; onClicked: d.trusted = !d.trusted }
                Action { visible: d.paired; text: "Forget"; danger: true; onClicked: { root.selected = ""; d.forget() } }
            }
        }
    }
    Text { visible: !(root.adapter?.enabled ?? false); text: "Bluetooth is off"; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12; Layout.alignment: Qt.AlignHCenter; Layout.margins: 10 }
}
