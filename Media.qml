pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Now-playing state shared by the idle pill and the control-center player.
Singleton {
    id: root
    readonly property var player: Mpris.players.values.find(p => p.isPlaying)
        ?? Mpris.players.values.find(p => p.trackTitle) ?? null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle ?? ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string art: player?.trackArtUrl ?? ""

    // brief "now playing" peek in the idle pill when the track changes
    property bool announce: false
    onTitleChanged: if (title && playing) { announce = true; peek.restart() }
    Timer { id: peek; interval: 3500; onTriggered: root.announce = false }

    // Mpris doesn't push position updates; poll while playing
    Timer { running: root.playing; interval: 1000; repeat: true; onTriggered: root.player?.positionChanged() }
}
