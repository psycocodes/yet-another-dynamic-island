import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "modules"

// One island per screen. Modes by priority: "call" > "hex" > "control" (expanded) > "toast" > "idle".
// Shared state (pop-outs, phone, tasks, calendar) lives in the singletons, so every screen shows the same thing.
// To add a module later: drop a QML file in modules/, add a mode name, and a Loader branch below.
PanelWindow {
    id: win
    required property var ipc
    color: "transparent"
    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay // above waybar (top layer)
    WlrLayershell.namespace: "island"
    WlrLayershell.keyboardFocus: (expanded || shooting) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    implicitWidth: 680 // fits the wide calendar/shelf panel; the mask keeps the rest click-through
    implicitHeight: 640 // room for the calendar page; the mask keeps the empty part click-through
    mask: Region { item: pill } // only the pill takes clicks; the rest stays click-through

    property bool expanded: false
    // tell the shared state which page is open where (used by togglePage)
    readonly property string panelKey: expanded ? (screen?.name ?? "") + ":" + content.page : ""
    onPanelKeyChanged: if (panelKey) Events.panel = panelKey
                       else if (Events.panel.startsWith((screen?.name ?? "") + ":")) Events.panel = ""
    property double lastShot: 0
    property bool shooting: false // screenshot picker open
    readonly property string hexState: Events.hexState
    property string prevHexState: "idle"
    property bool hexHoldDone: false
    readonly property string mode: Events.notice?.kind === "call" ? "call"
        : shooting ? "shot"
        : (hexState !== "idle" || hexHoldDone) ? "hex"
        : expanded ? "control"
        : Events.notice ? "toast" : "idle"
    readonly property bool notice: mode === "call" || mode === "toast"
    readonly property bool tucked: Events.hidden && mode === "idle" // waybar toggle: idle pill retracts into the edge
    readonly property string hexScopeState: (hexHoldDone && hexState === "idle") ? "done" : hexState

    onHexStateChanged: {
        if (hexState === "idle" && prevHexState !== "idle") {
            hexHoldDone = true
            doneHoldTimer.restart()
        } else if (hexState !== "idle") {
            hexHoldDone = false
            doneHoldTimer.stop()
        }
        prevHexState = hexState
    }
    Timer { id: doneHoldTimer; interval: 320; onTriggered: win.hexHoldDone = false }

    Connections {
        target: ipc
        function onToggled() { const f = Hyprland.focusedMonitor?.name; if (!f || f === win.screen?.name) win.expanded = !win.expanded }
        function onShotRequested() {
            const f = Hyprland.focusedMonitor?.name
            if (f && f !== win.screen?.name) return
            // Print twice in quick succession = full screen right away; once = open the picker;
            // a later press just toggles the picker closed
            const now = Date.now()
            if (win.shooting) {
                win.shooting = false
                if (now - win.lastShot < 700) Events.shoot("screen", false)
            } else { win.expanded = false; win.shooting = true }
            win.lastShot = now
        }
        // wasOpen is a snapshot taken before any screen reacts: if the page is open anywhere, every
        // screen closes it; otherwise only the focused screen opens it
        function onPageToggled(page, wasOpen) {
            if (wasOpen) { if (win.expanded && content.page === page) win.expanded = false; return }
            const f = Hyprland.focusedMonitor?.name
            if (!f || f === win.screen?.name) { win.expanded = true; content.page = page }
        }
        function onOpened(page) { const f = Hyprland.focusedMonitor?.name; if (!f || f === win.screen?.name) { win.expanded = true; content.page = page } }
    }

    HyprlandFocusGrab {
        windows: [win]
        active: win.expanded || win.shooting
        onCleared: { win.expanded = false; win.shooting = false }
    }

    Ear { anchors.right: pill.left; mirrored: false; opacity: win.tucked ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 200 } } }
    Ear { anchors.left: pill.right; mirrored: true; opacity: win.tucked ? 0 : 1; Behavior on opacity { NumberAnimation { duration: 200 } } }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0 // flush with the top edge, like a notch
        color: Theme.bg
        width: win.tucked ? 60 : (win.mode === "call" || win.mode === "shot") ? 380 : win.mode === "control" ? (content.wide ? 600 : 340) : win.notice ? 340 : win.mode === "hex" ? (hexScope.implicitWidth + 12) : idleBar.implicitWidth
        height: win.tucked ? 0 : win.mode === "control" ? content.implicitHeight + 24 : win.mode === "shot" ? shotBar.implicitHeight : win.notice ? notice.implicitHeight : 27 // 27 = waybar height
        visible: height > 0
        // square top corners (attached to the screen edge), rounded bottom
        topLeftRadius: 0; topRightRadius: 0
        bottomLeftRadius: win.mode === "control" ? 32 : (win.notice || win.mode === "shot") ? 26 : 13 // concentric: 20 px cards + 12 px padding
        bottomRightRadius: bottomLeftRadius
        clip: true

        Behavior on width  { NumberAnimation { duration: 440; easing.type: Easing.OutBack; easing.overshoot: 0.45 } } // spring with a small settle, not a bounce
        Behavior on height { NumberAnimation { duration: 440; easing.type: Easing.OutBack; easing.overshoot: 0.35 } }
        Behavior on bottomLeftRadius { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            enabled: win.mode === "idle" || win.mode === "hex"
            cursorShape: Qt.PointingHandCursor
            onClicked: win.expanded = true
        }
        Keys.onEscapePressed: win.expanded = false
        focus: win.expanded

        IdleBar {
            id: idleBar
            anchors.fill: parent
            opacity: win.mode === "idle" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
        HexScope {
            id: hexScope
            anchors.centerIn: parent
            state_: win.hexScopeState
            opacity: win.mode === "hex" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }
        ShotBar {
            id: shotBar
            anchors { top: parent.top; left: parent.left; right: parent.right }
            opacity: win.mode === "shot" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            onChosen: (m, e) => { win.shooting = false; Events.shoot(m, e) }
            onCancelled: win.shooting = false
        }
        Notice {
            id: notice
            anchors { top: parent.top; left: parent.left; right: parent.right }
            opacity: win.notice ? 1 : 0
            visible: opacity > 0
            scale: win.notice ? 1 : 0.92
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
        }
        ControlCenter {
            id: content
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
            opacity: win.mode === "control" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
            onCloseRequested: win.expanded = false
        }
        Item { // shelf-wide wheel capture: lets scrolling work anywhere inside the shelf window
            anchors.fill: parent
            z: 100
            visible: win.mode === "control" && content.page === "shelf"
            WheelHandler {
                target: null
                orientation: Qt.Vertical
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => content.scrollShelf(
                    e.y,
                    e.pixelDelta.y !== 0 ? e.pixelDelta.y * 3.0 : e.angleDelta.y * 2.4
                )
            }
            WheelHandler {
                target: null
                orientation: Qt.Horizontal
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => content.scrollShelf(
                    e.y,
                    e.pixelDelta.x !== 0 ? e.pixelDelta.x * 3.0 : e.angleDelta.x * 2.4
                )
            }
        }
    }
}
