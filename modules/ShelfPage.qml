import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import ".."

// Shelf (Dropover / Yoink style): pinned files + recent ones (downloads, screenshots, what the phone
// sent, files on the clipboard). Drag a tile into a browser/app to drop the file; click opens it;
// Ctrl+click multi-selects tiles for batch drag, copy, or pin/unpin; drop files onto the page to pin them.
ColumnLayout {
    id: root
    signal back()
    spacing: 10

    property var pinned: []
    property var recent: []
    property var selected: []
    readonly property bool allSelectedPinned: selected.length > 0 && selected.every(p => pinned.some(x => x.path === p))

    function toggleSelect(path) {
        const idx = selected.indexOf(path)
        selected = idx >= 0 ? selected.filter((_, i) => i !== idx) : selected.concat([path])
    }
    function copySelected() {
        if (!selected.length) return
        const uris = selected.map(p => "file://" + encodeURI(p)).join("\r\n") + "\r\n"
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy -t text/uri-list", "sh", uris])
    }
    function pinSelected() {
        if (!selected.length) return
        if (allSelectedPinned) {
            run(["unpin"].concat(selected))
        } else {
            const pinnedSet = new Set(pinned.map(x => x.path))
            const toPin = selected.filter(p => !pinnedSet.has(p))
            if (toPin.length) run(["pin"].concat(toPin))
        }
    }

    function run(args) { shelf.command = [Events.scripts + "/shelf.py"].concat(args); shelf.running = true }
    Process {
        id: shelf
        stdout: StdioCollector {
            onStreamFinished: {
                let r
                try { r = JSON.parse(text) } catch (e) { return }
                root.pinned = r.pinned; root.recent = r.recent
                const keep = new Set(r.pinned.concat(r.recent).map(x => x.path))
                root.selected = root.selected.filter(p => keep.has(p))
            }
        }
    }
    onVisibleChanged: {
        if (visible) run(["list"])
        else selected = []
    }

    PageHeader {
        Layout.fillWidth: true
        title: "Shelf"
        showPower: false; showOpen: false
        busy: shelf.running
        onBack: root.back()
        onRefresh: root.run(["list"])
        Rectangle { // selection counter pill; click clears selection
            visible: root.selected.length > 0
            height: 28; width: selRow.implicitWidth + 18; radius: 14
            color: Theme.pill
            Row {
                id: selRow; anchors.centerIn: parent; spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.selected.length + " selected"
                    color: Theme.text; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                }
                Glyph { anchors.verticalCenter: parent.verticalCenter; text: "󰅖"; size: 11; color: Theme.subtext }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.selected = [] }
        }
        IconButton {
            visible: root.selected.length > 0
            icon: "󰅍" // copy selected files as text/uri-list
            onClicked: root.copySelected()
        }
        IconButton {
            visible: root.selected.length > 0
            icon: root.allSelectedPinned ? "󰐄" : "󰐃"
            onClicked: root.pinSelected()
        }
    }

    readonly property var icons: ({ image: "󰋩", video: "󰕧", pdf: "󰈦", archive: "󰗄", doc: "󰈙", folder: "󰉋", other: "󰈔" })
    readonly property var badges: ({ download: "󰇚", screenshot: "󰄀", phone: "󰀲", clipboard: "󰅍", pinned: "󰐃" })

    component Tile: Item {
        id: t
        required property var modelData
        property bool isPinned: false
        readonly property bool isSelected: root.selected.indexOf(t.modelData.path) >= 0
        readonly property string url: "file://" + encodeURI(modelData.path)
        readonly property var dragItems: (t.isSelected && root.selected.length > 0) ? root.selected : [t.modelData.path]
        width: 70; height: 90

        // invisible stand-in that carries the real drag (so the tile itself stays put)
        Item {
            id: proxy
            width: 1; height: 1
            Drag.active: ma.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.mimeData: ({
                "text/uri-list": t.dragItems.map(p => "file://" + encodeURI(p)).join("\r\n") + "\r\n",
                "text/plain": t.dragItems.join("\n")
            })
        }
        Rectangle {
            id: thumb
            width: 62; height: 62; radius: 14
            y: 6 // breathing room above so the corner pin badge never gets clipped
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.pill
            border.width: t.isSelected ? 2 : 0
            border.color: Theme.fill
            scale: ma.pressed ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            ClippingRectangle {
                anchors { fill: parent; margins: 2 }
                radius: 12; color: "transparent"
                visible: t.modelData.kind === "image"
                Image { anchors.fill: parent; source: t.modelData.kind === "image" ? t.url : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(128, 128) }
            }
            Text { font.family: Theme.iconFont; anchors.centerIn: parent; visible: t.modelData.kind !== "image"
                text: root.icons[t.modelData.kind] ?? "󰈔"; font.pixelSize: 24; color: Theme.text }
            Rectangle { // selected checkmark
                visible: t.isSelected
                width: 18; height: 18; radius: 9
                anchors { left: parent.left; top: parent.top; margins: -3 }
                color: Theme.fill
                Glyph { anchors.fill: parent; text: "󰄬"; size: 10; color: Theme.fillText }
                z: 2
            }
            Rectangle { // where it came from (pinned items already show unpin at top-right)
                visible: !t.isPinned
                width: 18; height: 18; radius: 9
                anchors { right: parent.right; bottom: parent.bottom; margins: -3 }
                color: Theme.bg
                Glyph { anchors.fill: parent; text: root.badges[t.modelData.source] ?? ""; size: 10; color: Theme.subtext }
            }
            Rectangle { // pin / unpin (always visible, no hover state)
                width: 18; height: 18; radius: 9
                anchors { right: parent.right; top: parent.top; margins: -3 }
                color: Theme.bg
                Glyph { anchors.fill: parent; text: t.isPinned ? "󰐄" : "󰐃"; size: 9; color: Theme.subtext }
                MouseArea { id: pm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: root.run([t.isPinned ? "unpin" : "pin", t.modelData.path]) }
                z: 2
            }
        }
        Text {
            anchors { top: thumb.bottom; topMargin: 4; horizontalCenter: parent.horizontalCenter }
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle; textFormat: Text.PlainText; text: t.modelData.name
            color: t.isSelected ? Theme.text : Theme.subtext; font.family: Theme.font; font.pixelSize: 10
        }
        MouseArea {
            id: ma
            anchors.fill: thumb
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            drag.target: proxy
            onReleased: { proxy.x = 0; proxy.y = 0 }
            onClicked: mouse => {
                if (mouse.modifiers & Qt.ControlModifier) {
                    root.toggleSelect(t.modelData.path)
                    return
                }
                root.selected = []
                Quickshell.execDetached(t.modelData.kind === "folder" ? ["nautilus", t.modelData.path] : ["xdg-open", t.modelData.path])
            }
        }
    }

    component ShelfRow: ColumnLayout {
        id: sr
        property string title; property var items: []; property bool pinned: false
        readonly property real maxX: Math.max(0, fl.contentWidth - fl.width)
        readonly property bool canScroll: visible && maxX > 0
        function scrollBy(delta) { fl.scrollBy(delta) }
        readonly property alias contentXPos: fl.contentX
        Layout.fillWidth: true; spacing: 6
        Section { text: sr.title }
        Flickable {
            id: fl
            Layout.fillWidth: true; implicitHeight: 92
            contentWidth: tiles.implicitWidth + 12; clip: true
            flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds
            property real targetX: 0
            onWidthChanged: if (targetX > sr.maxX) targetX = sr.maxX
            onContentWidthChanged: if (targetX > sr.maxX) targetX = sr.maxX
            onMovementStarted: scrollAnim.stop()
            NumberAnimation {
                id: scrollAnim
                target: fl; property: "contentX"
                duration: 90; easing.type: Easing.OutCubic
            }
            function scrollBy(delta) {
                if (sr.maxX <= 0 || delta === 0) return
                // Accumulate against targetX while an animation is running so rapid events never drop delta.
                const base = scrollAnim.running ? targetX : contentX
                targetX = Math.max(0, Math.min(sr.maxX, base - delta))
                scrollAnim.to = targetX
                scrollAnim.restart()
            }
            Row { id: tiles; x: 6; spacing: 8; Repeater { model: sr.items; Tile { isPinned: sr.pinned } } }
        }
    }
    component Section: Text {
        Layout.leftMargin: 12
        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold; font.letterSpacing: 0.6
    }

    function scrollAt(yInShelf, delta) {
        let target = null
        if (pinnedRow.canScroll && recentRow.canScroll) {
            const splitY = (pinnedRow.mapToItem(root, 0, pinnedRow.height).y + recentRow.mapToItem(root, 0, 0).y) / 2
            target = yInShelf <= splitY ? pinnedRow : recentRow
        } else if (pinnedRow.canScroll) {
            target = pinnedRow
        } else if (recentRow.canScroll) {
            target = recentRow
        }
        if (target) target.scrollBy(delta)
    }

    DropArea { // drop files here (from Nautilus etc.) to pin them
        id: drop
        Layout.fillWidth: true
        implicitHeight: body.implicitHeight
        keys: ["text/uri-list"]
        onDropped: d => { if (d.hasUrls) { root.run(["pin"].concat(d.urls.map(u => u.toString()))); d.acceptProposedAction() } }
        Rectangle { // drop highlight
            anchors.fill: parent; radius: 20
            color: "transparent"; border.width: drop.containsDrag ? 1.5 : 0; border.color: Theme.subtext
        }
        ColumnLayout {
            id: body
            width: parent.width; spacing: 8
            // two rows at most: pinned (only when there is something pinned) and recent; each scrolls sideways
            ShelfRow { id: pinnedRow; visible: root.pinned.length > 0; title: "PINNED"; items: root.pinned; pinned: true }
            ShelfRow { id: recentRow; title: "RECENT"; items: root.recent }
        }
    }
}
