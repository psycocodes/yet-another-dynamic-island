import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

// Lock / sleep / log out / restart / restart to Windows / shut down.
// Anything that ends the session needs a second tap within 3 s.
ColumnLayout {
    id: root
    signal back()
    signal done()
    spacing: 8

    property string armed: "" // action waiting for its confirming tap
    property bool windowsReady: false
    onVisibleChanged: { armed = ""; if (visible) check.running = true }
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }
    Process { id: check; command: [Events.scripts + "/power.sh", "windows-ready"]; onExited: code => root.windowsReady = code === 0 }

    function fire(a, confirm) {
        if (confirm && armed !== a) { armed = a; disarm.restart(); return }
        armed = ""
        if (a === "windows" && !windowsReady) {
            Events.push({ kind: "toast", source: "power", icon: "󰖳", actions: [], subtitle: "Restart to Windows",
                          title: "Needs one-time setup (scripts/setup-windows-reboot.sh)" })
            return
        }
        done()
        Quickshell.execDetached([Events.scripts + "/power.sh", a])
    }

    PageHeader {
        Layout.fillWidth: true
        title: "Power"
        showPower: false; showRefresh: false; showOpen: false
        onBack: root.back()
    }

    // One row of equal buttons, most final first; session-ending ones need a second click.
    component Orb: Item {
        id: t
        property string icon; property string label; property string action
        property bool confirm: true; property color tint: "transparent"; property int size: 44
        readonly property bool tinted: tint.a > 0
        readonly property bool hot: root.armed === action
        Layout.fillWidth: true; Layout.preferredWidth: 1
        implicitHeight: 74
        Rectangle {
            id: orb
            width: t.size; height: t.size; radius: t.size / 2
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
            color: t.hot ? (t.tinted ? t.tint : Theme.fill)
                 : t.tinted ? Qt.alpha(t.tint, 0.22)
                 : Theme.pill
            Behavior on color { ColorAnimation { duration: 150 } }
            scale: m.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Glyph { anchors.fill: parent; text: t.icon; size: Math.round(t.size * 0.42)
                color: t.hot ? (t.tinted ? "#ffffff" : Theme.fillText) : t.tinted ? t.tint : Theme.text }
            MouseArea { id: m; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.fire(t.action, t.confirm) }
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
            text: t.hot ? "Again?" : t.label
            color: t.hot ? (t.tinted ? t.tint : Theme.text) : Theme.subtext
            font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Medium
        }
    }

    RowLayout { // most final first, all the same size
        Layout.fillWidth: true; spacing: 0
        Orb { icon: "󰐥"; label: "Shut Down"; action: "poweroff"; tint: "#e06c66" }
        Orb { icon: "󰜉"; label: "Restart"; action: "reboot"; tint: "#30d158" }
        Orb { icon: "󰖳"; label: "Windows"; action: "windows"; tint: "#4caeff" }
        Orb { icon: "󰍃"; label: "Log Out"; action: "logout" }
        Orb { icon: "󰒲"; label: "Sleep"; action: "sleep"; confirm: false }
        Orb { icon: "󰌾"; label: "Lock"; action: "lock"; confirm: false }
    }
}
