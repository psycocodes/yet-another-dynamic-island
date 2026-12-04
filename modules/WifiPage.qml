import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."

ColumnLayout {
    id: root
    property bool wifiOn: false
    signal back()
    signal openApp()
    signal changed()
    spacing: 8

    property var networks: []     // [{ssid, signal, secure, inUse, saved}]
    property string askFor: ""     // ssid waiting for a password
    property string status: ""
    property bool busy: scan.running || connect.running
    property string selected: ""   // ssid whose details card is open
    property string ip: ""

    // force = ask NetworkManager for a fresh scan (refresh button); otherwise use its cache
    function rescan(force) {
        if (scan.running) return
        scan.command = ["sh", "-c", "nmcli -t -f NAME con show; echo ---; nmcli -t -f IN-USE,SIGNAL,SECURITY,CHAN,SSID dev wifi list --rescan " + (force ? "yes" : "auto")
            + "; echo ---; nmcli -g IP4.ADDRESS dev show \"$(nmcli -t -f DEVICE,TYPE dev | awk -F: '$2==\"wifi\"{print $1; exit}')\" 2>/dev/null"]
        scan.running = true
    }
    onVisibleChanged: if (visible) { askFor = ""; status = ""; selected = ""; rescan(false) }

    // nmcli -t escapes ':' inside fields as '\:'
    function fields(line) { return line.replace(/\\:/g, "\u0001").split(":").map(f => f.replace(/\u0001/g, ":")) }

    Process {
        id: scan
        stdout: StdioCollector {
            onStreamFinished: {
                const [savedTxt, listTxt, ipTxt] = text.split("---\n")
                root.ip = (ipTxt || "").split("\n")[0].trim()
                const saved = new Set(savedTxt.split("\n"))
                const seen = {}
                for (const l of (listTxt || "").split("\n")) {
                    if (!l) continue
                    const f = root.fields(l), ssid = f.slice(4).join(":")
                    if (!ssid) continue
                    const n = { ssid, signal: parseInt(f[1]) || 0, security: f[2], chan: f[3], secure: f[2] !== "" && f[2] !== "--", inUse: f[0] === "*", saved: saved.has(ssid) }
                    if (!seen[ssid] || n.inUse || (!seen[ssid].inUse && n.signal > seen[ssid].signal)) seen[ssid] = n
                }
                root.networks = Object.values(seen).sort((a, b) => b.inUse - a.inUse || b.signal - a.signal)
            }
        }
    }
    Process {
        id: connect
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            root.status = code === 0 ? "" : (err.text.trim().split("\n").pop() || "Failed")
            root.askFor = ""; root.selected = ""; root.changed(); root.rescan(false)
        }
    }
    // args passed as an array, never through a shell (SSIDs/passwords are untrusted text)
    function join(n, pw) {
        root.status = "Connecting to " + n.ssid + "…"
        connect.command = n.inUse ? ["nmcli", "con", "down", "id", n.ssid]
            : pw ? ["nmcli", "dev", "wifi", "connect", n.ssid, "password", pw]
            : n.saved ? ["nmcli", "con", "up", "id", n.ssid]
            : ["nmcli", "dev", "wifi", "connect", n.ssid]
        connect.running = true
    }
    function icon(s) { return s > 75 ? "󰤨" : s > 50 ? "󰤥" : s > 25 ? "󰤢" : "󰤟" }

    PageHeader {
        Layout.fillWidth: true; title: "Wi-Fi"; on: root.wifiOn; busy: root.busy
        onBack: root.back(); onOpenApp: root.openApp(); onRefresh: root.rescan(true)
        onToggle: Quickshell.execDetached(["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"]), root.changed()
    }
    Text { visible: root.status !== ""; text: root.status; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11; Layout.fillWidth: true; elide: Text.ElideRight }

    Rectangle { // inline password prompt for a new secured network
        visible: root.askFor !== ""
        Layout.fillWidth: true; implicitHeight: 36; radius: 18; color: Theme.pill
        TextInput {
            id: pw
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password; color: Theme.text; font.family: Theme.font; font.pixelSize: 12
            onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
            onAccepted: root.join(root.networks.find(n => n.ssid === root.askFor), text)
            Keys.onEscapePressed: root.askFor = ""
            Text { visible: !parent.text; text: "Password for " + root.askFor; color: Theme.subtext; font: parent.font; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 260)
        visible: root.wifiOn
        clip: true; spacing: 2
        model: root.networks
        delegate: ListRow {
            required property var modelData
            icon: root.icon(modelData.signal); title: modelData.ssid
            subtitle: modelData.inUse ? "Connected" : modelData.saved ? "Saved" : modelData.secure ? "Secured" : "Open"
            active: modelData.inUse
            expanded: root.selected === modelData.ssid
            onClicked: root.selected = expanded ? "" : modelData.ssid

            Detail { label: "Signal"; value: modelData.signal + "%" }
            Detail { label: "Security"; value: modelData.secure ? modelData.security : "None" }
            Detail { label: "Channel"; value: modelData.chan }
            Detail { label: "IP address"; value: modelData.inUse ? root.ip : "" }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Action {
                    text: modelData.inUse ? "Disconnect" : "Connect"; primary: true
                    onClicked: (modelData.secure && !modelData.saved && !modelData.inUse) ? root.askFor = modelData.ssid : root.join(modelData)
                }
                Action {
                    visible: modelData.saved; text: "Forget"; danger: true
                    onClicked: { root.status = "Forgot " + modelData.ssid; connect.command = ["nmcli", "con", "delete", "id", modelData.ssid]; connect.running = true }
                }
            }
        }
    }
    Text { visible: !root.wifiOn; text: "Wi-Fi is off"; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12; Layout.alignment: Qt.AlignHCenter; Layout.margins: 10 }
}
