import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// KDE Connect phone page: status card, quick actions, reconnect/restart when unreachable.
ColumnLayout {
    id: root
    signal back()
    signal openApp()
    spacing: Theme.gap

    PageHeader {
        Layout.fillWidth: true
        title: Phone.name || "Phone"
        showPower: false
        busy: Phone.busy
        onBack: root.back()
        onRefresh: Phone.run("refresh") // "Reconnect": rescan the network for the phone
        onOpenApp: root.openApp()
    }

    // status card
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 56; radius: 20
        color: Theme.pill
        Rectangle {
            id: badge
            width: 38; height: 38; radius: 19
            anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
            color: Phone.reachable ? Theme.fill : Theme.pillHover
            Glyph { anchors.fill: parent; text: "󰀲"; size: 18; color: Phone.reachable ? Theme.fillText : Theme.subtext }
        }
        Column {
            anchors { left: badge.right; leftMargin: 10; right: bat.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                text: Phone.name || "No phone paired"; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight
                text: !Phone.id ? "Pair it in KDE Connect" : !Phone.reachable ? "Not reachable" :
                      "Connected" + (Phone.network ? " · " + Phone.network : "") + (Phone.signal >= 0 ? "  " + ["󰢼", "󰢽", "󰢾", "󰢿", "󰢿"][Math.min(4, Phone.signal)] : "")
                color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11 }
        }
        AppleBattery {
            id: bat
            visible: Phone.battery >= 0
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            percent: Math.max(0, Phone.battery); charging: Phone.charging
        }
    }

    // retry row, only when the phone can't be reached
    RowLayout {
        visible: !Phone.reachable
        Layout.fillWidth: true; spacing: 8
        Action { text: Phone.busy ? "Working…" : "Reconnect"; primary: true; onClicked: Phone.run("refresh") }
        Action { text: "Restart KDE Connect"; onClicked: Phone.run("restart") }
    }

    // quick actions
    // one row of six round buttons, like the power menu
    component Act: Item {
        id: a
        property string icon; property string label; property bool needsPhone: true
        signal hit()
        readonly property bool ok: !needsPhone || Phone.reachable
        Layout.fillWidth: true; Layout.preferredWidth: 1
        implicitHeight: 70
        opacity: ok ? 1 : 0.4
        IconButton {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
            size: 44; iconSize: 17
            enabled: a.ok
            icon: a.icon
            onClicked: a.hit()
        }
        Text { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: a.label; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 9; font.weight: Font.Medium }
    }
    RowLayout {
        Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4; spacing: 2 // keeps "Commands" off the wall
        Act { icon: "󰂞"; label: "Ring"; onHit: Phone.run("ring") }
        Act { icon: "󰒊"; label: "Ping"; onHit: Phone.run("ping") }
        Act { icon: "󰆒"; label: "Clipboard"; onHit: Phone.run("clip") }
        Act { icon: "󰕒"; label: "Send"; onHit: Phone.run("file") }
        Act { icon: "󰉋"; label: "Browse"; onHit: Phone.run("browse") }
        // Run-commands are PC commands the phone can trigger; they're edited in the KDE Connect app
        Act { icon: "󰆍"; label: "Commands"; needsPhone: false; onHit: root.openApp() }
    }
}
