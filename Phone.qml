pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// KDE Connect phone state (first paired phone), polled from scripts/phone.sh.
Singleton {
    id: root
    property string id: ""
    property string name: ""
    property bool reachable: false
    property int battery: -1
    property bool charging: false
    property string network: ""
    property int signal: -1
    property bool busy: false // true while a reconnect/restart runs

    function run(action, arg) { // fire-and-forget phone.sh action, then refresh state
        const p = job.createObject(root, { command: [Events.scripts + "/phone.sh", action].concat(arg ? [arg] : []) })
        if (action === "refresh" || action === "restart") busy = true
        p.running = true
    }
    function update() { poll.running = true }

    Component {
        id: job
        Process {
            id: jp
            stdout: StdioCollector { id: out }
            onExited: code => {
                // scripts print a one-line reason when an action can't run (e.g. sshfs missing); show it
                if (code !== 0 && out.text.trim())
                    Events.push({ kind: "toast", source: "phone", icon: "󰀲", actions: [], subtitle: Phone.name || "Phone", title: out.text.trim() })
                root.busy = false; poll.running = true; destroy()
            }
        }
    }
    Process {
        id: poll
        command: [Events.scripts + "/phone.sh", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                let s
                try { s = JSON.parse(text) } catch (e) { return }
                root.id = s.id || ""
                root.name = s.name || ""
                root.reachable = !!s.reachable
                root.battery = s.reachable && s.battery >= 0 && s.battery <= 100 ? s.battery : -1
                root.charging = !!s.charging
                root.network = s.network || ""
                root.signal = s.signal ?? -1
            }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: poll.running = true }
}
