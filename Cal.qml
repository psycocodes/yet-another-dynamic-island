pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Calendar data from scripts/cal.py (iCal URLs in ~/.local/share/island/calendars.txt).
Singleton {
    id: root
    property string month: Qt.formatDate(new Date(), "yyyy-MM") // month shown in the grid
    property var busy: []
    property var days: ({}) // "yyyy-MM-dd" -> events (month grid ±1 week + the next 15 days)
    property string view: "month" // week | month (kept between openings)
    property string selected: Qt.formatDate(new Date(), "yyyy-MM-dd")
    onSelectedChanged: month = selected.slice(0, 7) // week paging can cross months; the data window follows
    property var today: []
    property var tomorrow: []
    property string error: ""
    property bool loading: false
    property int calendars: 0
    property var cals: [] // [{id, name, color}] per feed, in event "cal" index order
    readonly property var google: ["#039be5", "#33b679", "#f4511e", "#8e24aa", "#e67c73", "#f6bf26", "#3f51b5", "#0b8043",
                                   "#d50000", "#7986cb", "#795548", "#616161"]
    function colorOf(i) { return cals[i]?.color ?? google[i % google.length] }
    // tap a calendar's name: hide/show its events (cal.py remembers, then we reload)
    function toggleCal(i) {
        const c = cals[i]; if (!c) return
        cals = cals.map((x, j) => j === i ? Object.assign({}, x, { hidden: !x.hidden }) : x)
        toggler.command = [Events.scripts + "/cal.py", "toggle", c.id]; toggler.running = true
    }
    Process { id: toggler; onExited: root.load() }
    // tap a calendar's dot: step to the next Google colour and remember it
    function cycleColor(i) {
        const c = cals[i]; if (!c) return
        const next = google[(google.indexOf(c.color) + 1) % google.length]
        cals = cals.map((x, j) => j === i ? Object.assign({}, x, { color: next }) : x)
        Quickshell.execDetached([Events.scripts + "/cal.py", "color", c.id, next])
    }

    // add the iCal link on the clipboard (one per calendar; copy it from Google Calendar settings)
    function addFromClipboard() {
        const p = adder.createObject(root)
        p.running = true
    }
    Component {
        id: adder
        Process {
            command: ["sh", "-c", "wl-paste -n 2>/dev/null | head -c 4096 | \"$0\" add", Events.scripts + "/cal.py"]
            stdout: StdioCollector {
                onStreamFinished: {
                    let r
                    try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "Couldn't add calendar" } }
                    Events.push({ kind: "toast", source: "cal", icon: "󰃭", actions: [],
                                  title: r.ok ? "Calendar " + r.count + " added" : r.error, subtitle: "Calendar" })
                    if (r.ok) root.load()
                }
            }
            onExited: destroy()
        }
    }

    function load() { if (!proc.running) { loading = true; proc.command = [Events.scripts + "/cal.py", month]; proc.running = true } }
    onMonthChanged: load()

    // next timed event still to come today, for the control-center pill
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var next: {
        const now = Qt.formatTime(clock.date, "HH:mm")
        return today.find(e => !e.allDay && e.end > now) ?? today.find(e => e.allDay) ?? null
    }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                let r
                try { r = JSON.parse(text) } catch (e) { root.error = "calendar script failed"; return }
                root.busy = r.busy; root.days = r.days ?? {}; root.today = r.today; root.tomorrow = r.tomorrow; root.error = r.error; root.calendars = r.calendars ?? 0; root.cals = r.cals ?? []
            }
        }
    }
    Timer { interval: 600000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.load() }
}
