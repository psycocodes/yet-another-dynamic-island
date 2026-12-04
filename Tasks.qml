pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Today's tasks from the Obsidian daily note (scripts/tasks.py does all reading/writing).
Singleton {
    id: root
    readonly property int endOfDayHour: Config.endOfDayHour // after this, an empty day shows the badge on the idle pill
    property var tasks: []
    property int max: 3
    property string error: ""
    readonly property int doneCount: tasks.filter(t => t.done).length
    readonly property bool dayEnded: clock.hours >= endOfDayHour && tasks.length === 0

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string day: Qt.formatDate(clock.date, "yyyy-MM-dd")
    onDayChanged: run("list")

    function add(text) { run("add", text) }
    function toggle(i) { run("toggle", String(i)) }
    function remove(i) { run("delete", String(i)) }
    function later(i) { run("later", String(i)) }

    function run(cmd, arg) {
        const p = job.createObject(root, { command: [Events.scripts + "/tasks.py", cmd].concat(arg !== undefined ? [arg] : []), environment: ({ ISLAND_VAULT: Config.vault }) })
        p.running = true
    }
    Component {
        id: job
        Process {
            stdout: StdioCollector {
                onStreamFinished: {
                    let r
                    try { r = JSON.parse(text) } catch (e) { return }
                    if (r.error) { root.error = r.error; return }
                    root.error = ""
                    root.tasks = r.tasks
                    root.max = r.max
                }
            }
            onExited: destroy()
        }
    }
    // re-read when the note changes (edited in Obsidian, or synced from another device)
    FileView {
        path: Config.vault ? Config.vault + "/Daily/" + root.day + ".md" : ""
        watchChanges: true
        onFileChanged: root.run("list")
        onLoaded: root.run("list")
        onLoadFailed: root.run("list")
    }
    // the watch can't see a note that doesn't exist yet (created later in Obsidian), so also poll
    Timer { interval: 60000; running: true; repeat: true; onTriggered: root.run("list") }
    Component.onCompleted: run("list")
}
