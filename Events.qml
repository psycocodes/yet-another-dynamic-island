pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// One instance for all screens: KDE Connect events + Discord call notifications -> pop-outs, plus the hide flag.
// A notice is {kind: "call"|"toast", source, title, subtitle, icon, url, number, actions: [names]}.
Singleton {
    id: root
    readonly property string scripts: Quickshell.env("HOME") + "/.config/quickshell/island/scripts"
    property var notice: null
    property var queue: []
    property string panel: "" // "<screen>:<page>" of the open control center, "" when closed
    property bool hidden: false // waybar toggle; pop-outs still show while hidden
    property var phoneNote: null   // KDE Connect's own call notification; carries the "Mute Call" action
    property var discordNote: null // Vesktop's call notification; its default action focuses the call

    function push(n) {
        if (n.kind === "call") { // calls jump the queue; a displaced toast waits behind them
            if (notice && notice.kind !== "call") queue = [notice].concat(queue)
            notice = n; toastTimer.stop(); callTimer.restart(); return
        }
        if (!notice) { notice = n; toastTimer.restart() } else queue = queue.concat([n])
    }
    function dismiss() {
        toastTimer.stop(); callTimer.stop()
        // clear the reference before dismissing, so the note's closed handler doesn't dismiss twice
        if (notice?.source === "discord") { const d = discordNote; discordNote = null; d?.dismiss() }
        if (notice?.kind === "call" && notice.source === "phone") { const p = phoneNote; phoneNote = null; p?.dismiss() }
        notice = queue.length ? queue[0] : null
        queue = queue.slice(1)
        if (notice) (notice.kind === "call" ? callTimer : toastTimer).restart()
    }
    function act(a) {
        const n = notice
        if (!n) return
        if (a === "reject" && n.source === "phone") phoneNote?.actions.find(x => /mute/i.test(x.text))?.invoke() // closest to declining
        else if (a === "silence") // Discord's ring plays from its own audio stream: mute it briefly, then restore
            Quickshell.execDetached(["sh", "-c", "pactl list sink-inputs | awk '/^Sink Input/{id=substr($3,2)} /application.(name|process.binary) = .*([Vv]esktop|[Dd]iscord)/{print id}' | sort -u | while read i; do pactl set-sink-input-mute $i 1; (sleep 12; pactl set-sink-input-mute $i 0) & done"])
        else if (a === "focus") {
            const def = discordNote?.actions.find(x => x.identifier === "default")
            if (def) def.invoke(); else Quickshell.execDetached(["vesktop"]) // second launch focuses the window
        }
        else if (a === "sms") Quickshell.execDetached([scripts + "/phone.sh", "sms", n.number, "Can't talk right now, I'll call you back."])
        else if (a === "open") Quickshell.execDetached(["xdg-open", n.url])
        else if (a === "folder") Quickshell.execDetached(["nautilus", "--select", decodeURIComponent(n.url.replace(/^file:\/\//, ""))]) // xdg default for folders is an editor here
        else if (a === "edit") Quickshell.execDetached([scripts + "/shot.sh", "annotate", n.url.replace(/^file:\/\//, "")])
        else if (a === "phone") Quickshell.execDetached([scripts + "/phone.sh", "share", n.url.replace(/^file:\/\//, "")]) // send to the phone over KDE Connect
        else if (a === "copy") Quickshell.execDetached(["wl-copy", n.url])
        dismiss()
    }
    Timer { id: toastTimer; interval: 6000; onTriggered: root.dismiss() }
    Timer { id: callTimer; interval: 30000; onTriggered: root.dismiss() } // no reliable "call ended" signal

    // screenshots: run shot.sh, then a toast with a thumbnail (it's already on the clipboard)
    function shoot(mode, edit) {
        const p = shotJob.createObject(root, { command: [scripts + "/shot.sh", mode].concat(edit ? ["edit"] : []) })
        p.running = true
    }
    Component {
        id: shotJob
        Process {
            stdout: StdioCollector {
                onStreamFinished: {
                    const path = text.trim()
                    if (path) root.push({ kind: "toast", source: "shot", icon: "󰄀", title: path.replace(/^.*\//, ""),
                        subtitle: "Screenshot · copied", image: "file://" + path, url: "file://" + path,
                        actions: ["edit", "phone", "folder"] })
                }
            }
            onExited: destroy()
        }
    }

    // KDE Connect can't answer a phone call; "reject" mutes the ringer (when the daemon offers it) and hides the banner
    function phoneActions(num) { return (num ? ["sms"] : []).concat(["reject"]) }

    NotificationServer {
        actionsSupported: true
        imageSupported: true
        bodySupported: true
        onNotification: n => root.onNote(n)
    }
    function onNote(n) {
        const app = (n.appName + " " + n.desktopEntry).toLowerCase()
        if (/kde ?connect/.test(app)) {
            // the call notification arrives around the same time as callReceived, in either order
            if (n.actions.some(x => /mute/i.test(x.text))) {
                n.tracked = true; phoneNote = n
            }
            return // its other notifications duplicate the island's own pop-outs
        }
        const text = n.summary + " " + n.body
        if (/vesktop|discord|vencord|equibop|legcord/.test(app) && /incoming call|is calling|calling you|started a call/i.test(text)) {
            n.tracked = true; discordNote = n
            n.closed.connect(() => { if (root.discordNote === n) { root.discordNote = null; if (root.notice?.source === "discord") root.dismiss() } })
            push({ kind: "call", source: "discord", title: n.summary || "Discord", subtitle: "Discord", icon: "󰙯",
                   image: n.image, actions: ["silence", "focus"] })
        }
        // anything else is dropped: the island isn't a general notification centre (yet)
    }

    function baseName(u) { return decodeURIComponent(u.replace(/\/+$/, "").replace(/^.*\//, "")) }
    function isPhone(path) { return Phone.id !== "" && path.indexOf(Phone.id) >= 0 }

    function onBus(line) {
        let m
        try { m = JSON.parse(line) } catch (e) { return }
        const d = m.payload?.data ?? []
        const dev = Phone.name || "Phone"
        if (m.member === "callReceived" && isPhone(m.path)) {
            const [ev, num, name] = [String(d[0]), String(d[1] ?? ""), String(d[2] ?? "")]
            const who = name || num || "Unknown caller"
            const ringing = notice?.kind === "call" && notice.source === "phone"
            if (ev === "ringing")
                push({ kind: "call", source: "phone", title: who, subtitle: dev, icon: "󰏲",
                       number: num, actions: phoneActions(num) })
            else if (ev === "missedCall") {
                if (ringing) dismiss()
                push({ kind: "toast", source: "phone", title: who, subtitle: "Missed call", icon: "󰏲", number: num,
                       actions: num ? ["sms"] : [] })
            } else if (ringing) dismiss() // talking / anything else ends the ring
        } else if (m.member === "shareReceived" && isPhone(m.path)) {
            const u = String(d[0] ?? "")
            const file = u.startsWith("file:")
            push({ kind: "toast", source: "phone", title: file ? baseName(u) : u, subtitle: "Received from " + dev,
                   icon: file ? "󰈔" : "󰌷", url: u, actions: file ? ["open", "folder"] : ["open", "copy"] })
        } else if (m.type === "method_call" && isPhone(m.path) && /^share(Url|Urls|Text)$/.test(m.member)) {
            const items = m.member === "shareUrls" ? (d[0] ?? []) : [d[0] ?? ""]
            const text = m.member === "shareText"
            const title = text ? String(items[0]).slice(0, 60)
                        : items.length > 1 ? items.length + " files" : baseName(String(items[0]))
            push({ kind: "toast", source: "phone", title: title, subtitle: "Sent to " + dev,
                   icon: text ? "󰆒" : "󰒊", actions: [] })
        }
    }

    Process {
        id: bus
        running: true
        command: ["busctl", "--user", "monitor", "--json=short",
            "--match", "type='signal',interface='org.kde.kdeconnect.device.telephony',member='callReceived'",
            "--match", "type='signal',interface='org.kde.kdeconnect.device.share',member='shareReceived'",
            "--match", "type='method_call',interface='org.kde.kdeconnect.device.share'"]
        stdout: SplitParser { onRead: l => root.onBus(l) }
        onExited: busRetry.start()
    }
    Timer { id: busRetry; interval: 3000; onTriggered: bus.running = true }

    // Hex dictation state (idle | recording | transcribing), one long-lived poll loop for all screens.
    // timeout + "${s:-idle}": a hung or dead hex must read as idle, or the island stays stuck in the mic view.
    property string hexState: "idle"
    Process {
        running: true
        command: ["sh", "-c", "while :; do s=$(timeout 1 hex status --json 2>/dev/null | sed -n 's/.*\"state\": *\"\\([^\"]*\\)\".*/\\1/p' | head -1); echo \"${s:-idle}\"; sleep 0.25; done"]
        stdout: SplitParser { onRead: d => root.hexState = d.trim() || "idle" }
    }

    // hide flag: ~/.cache/island/hidden holds "1" when hidden (waybar's island-toggle.sh writes it)
    readonly property string hiddenPath: Quickshell.env("HOME") + "/.cache/island/hidden"
    FileView {
        id: hiddenFile
        path: root.hiddenPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.hidden = text().trim() === "1"
        onLoadFailed: root.hidden = false
    }
    Process { // file must exist for the watch to work
        running: true
        command: ["sh", "-c", "mkdir -p ~/.cache/island; [ -e ~/.cache/island/hidden ] || echo 0 > ~/.cache/island/hidden"]
        onExited: hiddenFile.reload()
    }
}
