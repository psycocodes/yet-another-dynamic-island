pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Laptop battery + power profile, shared by the idle pill indicators and the control center.
Singleton {
    id: root
    readonly property var bat: UPower.displayDevice
    readonly property int percent: Math.round((bat?.percentage ?? 1) * 100)
    readonly property bool charging: bat?.state === UPowerDeviceState.Charging || bat?.state === UPowerDeviceState.FullyCharged
        || bat?.state === UPowerDeviceState.PendingCharge // plugged in, held below 100 % by the charge limit
    readonly property bool lowBattery: (bat?.isLaptopBattery ?? false) && !charging && percent <= 20
    property bool powerSaver: false

    function setPowerSaver(on) { setter.command = ["powerprofilesctl", "set", on ? "power-saver" : "balanced"]; setter.running = true }
    Process { id: setter; onExited: { poll.running = true; Quickshell.execDetached(["pkill", "-RTMIN+11", "waybar"]) } } // waybar battery turns yellow now, not on its next poll
    Process {
        id: poll
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector { onStreamFinished: root.powerSaver = text.trim() === "power-saver" }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: poll.running = true }

    // Default output kind: speaker | wired | bt | bt-call (Bluetooth in headset/HFP mode: mic on, poor sound) | hdmi
    property string audioKind: "speaker"
    Process {
        id: audioWatch
        running: true
        command: [Events.scripts + "/audio-kind.sh"]
        stdout: SplitParser { onRead: l => root.audioKind = l.trim() || "speaker" }
        onExited: audioRetry.start()
    }
    Timer { id: audioRetry; interval: 3000; onTriggered: audioWatch.running = true }
}
