import QtQuick
import QtQuick.Layouts
import ".."

// "‹ Title ......  [busy] [toggle] [open app]" row used by sub-pages
RowLayout {
    id: root
    property string title
    property bool on: false
    property bool busy: false
    property bool showPower: true
    property bool showRefresh: true
    property bool showOpen: true
    default property alias extra: slot.data // page-specific buttons, placed before refresh
    signal back()
    signal toggle()
    signal openApp()
    signal refresh()
    spacing: 8
    component IconBtn: IconButton { signal hit(); onClicked: hit() }
    IconBtn { icon: "󰅁"; onHit: root.back() }
    Text { text: root.title; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
    Row { id: slot; spacing: 8 }
    IconBtn { // refresh; spins while scanning
        icon: "󰑐"; visible: root.showRefresh; onHit: root.refresh()
        RotationAnimation on rotation { running: root.busy; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onStopped: parent.rotation = 0 }
    }
    IconBtn { icon: "󰐥"; hot: root.on; visible: root.showPower; onHit: root.toggle() }
    IconBtn { icon: "󰏌"; visible: root.showOpen; onHit: root.openApp() } // open the full settings app
}
