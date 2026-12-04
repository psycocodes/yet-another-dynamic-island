pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

// Tracks active mic, camera, and screen-sharing usage + system-wide mute/block state.
Singleton {
    id: root

    PwObjectTracker { objects: [Pipewire.defaultAudioSource] }
    PwObjectTracker { objects: Pipewire.nodes.values }
    PwObjectTracker { objects: Pipewire.linkGroups.values }

    readonly property bool micMuted: Pipewire.defaultAudioSource?.audio?.muted ?? false

    readonly property bool micUsing: {
        for (const g of Pipewire.linkGroups.values) {
            if (!g || g.state !== PwLinkState.Active) continue
            const src = g.source
            const dst = g.target
            if (!src || !dst || src.isSink) continue
            if (!dst.isStream || (dst.type & PwNodeType.AudioInStream) !== PwNodeType.AudioInStream) continue
            const props = dst.properties || {}
            if (props["stream.monitor"] === "true") continue
            if (props["media.class"] !== "Stream/Input/Audio") continue
            const app = (props["application.name"] || dst.name || "").toLowerCase()
            if (app === "cava" || app === "quickshell" || app === "quickshell peak detect" || app === "island-meter") continue
            return true
        }
        return false
    }

    readonly property bool pwScreenSharing: {
        for (const g of Pipewire.linkGroups.values) {
            if (!g || g.state !== PwLinkState.Active) continue
            const src = g.source
            if (!src || (src.type & PwNodeType.VideoSource) !== PwNodeType.VideoSource) continue
            const sProps = src.properties || {}
            if (sProps["media.role"] === "Camera") continue
            const app = (g.target?.properties?.["application.name"] || g.target?.name || "").toLowerCase()
            if (app === "obs") continue
            return true
        }
        return false
    }

    readonly property bool pwCameraUsing: {
        for (const g of Pipewire.linkGroups.values) {
            if (!g || g.state !== PwLinkState.Active) continue
            const src = g.source
            if (src && src.properties?.["media.role"] === "Camera") return true
        }
        return false
    }

    readonly property bool pwCameraMuted: {
        for (const n of Pipewire.nodes.values) {
            if (n && n.properties?.["media.role"] === "Camera" && n.audio?.muted) return true
        }
        return false
    }

    property int hyprScreencastCount: 0
    property bool v4l2CameraUsing: false
    property bool hwCameraBlocked: false

    readonly property bool screenSharing: hyprScreencastCount > 0 || pwScreenSharing
    readonly property bool cameraUsing: pwCameraUsing || v4l2CameraUsing
    readonly property bool cameraMuted: pwCameraMuted || hwCameraBlocked
    readonly property bool anyActive: micUsing || cameraUsing || screenSharing

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "screencast") return
            const first = (event.data || "").split(",")[0]
            if (first === "1") root.hyprScreencastCount += 1
            else if (first === "0" && root.hyprScreencastCount > 0) root.hyprScreencastCount -= 1
        }
    }

    Process {
        id: initShareCheck
        running: true
        command: ["sh", "-c", "test -e ~/.cache/setwal/sharing && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "1" && root.hyprScreencastCount === 0) root.hyprScreencastCount = 1
        }
    }

    Process {
        id: camProbe
        command: ["sh", "-c",
            "devs=$(ls /dev/video* 2>/dev/null); using=0; " +
            "if [ -n \"$devs\" ]; then " +
            "  pids=$(fuser $devs 2>/dev/null); " +
            "  for p in $pids; do " +
            "    c=$(cat /proc/$p/comm 2>/dev/null); " +
            "    case \"$c\" in pipewire|wireplumber|\"\") ;; *) using=1; break ;; esac; " +
            "  done; " +
            "fi; " +
            "blocked=0; " +
            "for a in /sys/class/video4linux/video*/device/authorized; do " +
            "  [ -e \"$a\" ] || continue; " +
            "  [ \"$(cat \"$a\" 2>/dev/null)\" = \"0\" ] && blocked=1; " +
            "done; " +
            "if [ \"$blocked\" = \"0\" ] && [ -n \"$devs\" ] && command -v v4l2-ctl >/dev/null 2>&1; then " +
            "  for d in $devs; do " +
            "    if v4l2-ctl -d \"$d\" --get-ctrl=privacy 2>/dev/null | grep -q ': 1'; then blocked=1; break; fi; " +
            "  done; " +
            "fi; " +
            "echo \"$using $blocked\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(" ")
                root.v4l2CameraUsing = parts[0] === "1"
                root.hwCameraBlocked = parts[1] === "1"
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!camProbe.running) camProbe.running = true
    }
}
