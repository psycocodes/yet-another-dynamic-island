pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings from ~/.config/island/config.json (template: config.example.json). A missing file or key keeps its default.
Singleton {
    readonly property string font: c.font
    readonly property string iconFont: c.iconFont
    readonly property int endOfDayHour: c.endOfDayHour
    readonly property string vault: expand(c.vault) || Quickshell.env("ISLAND_VAULT") || ""
    readonly property string fileManager: c.fileManager
    readonly property string discordCommand: c.discordCommand

    function expand(p) { return p.startsWith("~/") ? Quickshell.env("HOME") + p.slice(1) : p }

    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/island/config.json"
        watchChanges: true
        onFileChanged: reload()
        JsonAdapter {
            id: c
            property string font: "SF Pro"
            // proportional Nerd Font: the Mono variants shift icons off-centre
            property string iconFont: "JetBrainsMono Nerd Font Propo"
            property int endOfDayHour: 14       // after this hour an empty task list shows the badge on the idle pill
            property string vault: ""           // Obsidian vault; today's tasks come from <vault>/Daily/YYYY-MM-DD.md
            property string fileManager: "nautilus" // must support --select (nautilus, dolphin)
            property string discordCommand: "vesktop"
        }
    }
}
