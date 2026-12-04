import QtQuick
import Quickshell.Services.Pipewire
import ".."
import "dotScope.js" as DotSim

// GPU-rendered Hex Dot Scope visualizer replicated from anomalyco/hex.
// Zero CPU loops: JS only updates ~25 scalar physics variables per frame while
// dot_scope.frag renders the 43x9 braided oscilloscope field on the GPU.
Item {
    id: root
    property string state_: "idle" // idle | recording | transcribing | done | failed

    readonly property string stage: state_ === "transcribing" ? "processing"
        : state_ === "done" ? "done"
        : state_ === "failed" ? "failed"
        : "recording"
    readonly property bool scopeShown: state_ !== "idle" && state_ !== "done"

    property var scope: DotSim.createScope()
    property string prevState: "idle"

    implicitWidth: stage === "recording" ? 94 : 66
    implicitHeight: 21
    Behavior on implicitWidth { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

    onState_Changed: {
        if (state_ === "recording" && (prevState === "idle" || prevState === "done" || prevState === "failed")) {
            scope = DotSim.restartScope(scope)
        }
        prevState = state_
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSource] }
    PwNodePeakMonitor {
        id: peakMon
        node: Pipewire.defaultAudioSource
        enabled: root.stage === "recording" && root.visible
    }

    Timer {
        interval: 25
        running: root.visible
        repeat: true
        onTriggered: {
            const loudness = root.stage === "recording"
                ? DotSim.loudnessFromRms(peakMon.peak)
                : -120.0
            DotSim.advanceScope(root.scope, 0.025, root.stage, root.scopeShown, loudness)
            const u = DotSim.scopeUniforms(root.scope)
            const dpr = Screen.devicePixelRatio || 1.0
            shader.u_size = Qt.vector4d(shader.width, shader.height, dpr, u.opacity)
            shader.u_plate = Qt.vector4d(u.width, u.height, u.scale, u.softness)
            shader.u_grid = Qt.vector4d(2.25, 41.0, 9.0, u.height * 0.5)
            shader.u_state = Qt.vector4d(u.glow, u.grid, u.live, u.cool)
            shader.u_wave = Qt.vector4d(u.carrier, u.rest, u.flowOffset, u.flowSpacing)
            shader.u_phases = Qt.vector4d(u.phases[0], u.phases[1], u.phases[2], u.phases[3])
            shader.u_scan = Qt.vector4d(u.stageNum, u.elapsed, u.speedAtDone, 1.0)
            shader.u_base = Qt.vector4d(u.base[0], u.base[1], u.base[2], 1.0)
            shader.u_core = Qt.vector4d(u.core[0], u.core[1], u.core[2], 1.0)
            const h = u.hist
            shader.u_hist0 = Qt.vector4d(h[0], h[1], h[2], h[3])
            shader.u_hist1 = Qt.vector4d(h[4], h[5], h[6], h[7])
            shader.u_hist2 = Qt.vector4d(h[8], h[9], h[10], h[11])
            shader.u_hist3 = Qt.vector4d(h[12], h[13], h[14], h[15])
        }
    }

    ShaderEffect {
        id: shader
        anchors.centerIn: parent
        width: 94
        height: 21
        property vector4d u_size: Qt.vector4d(94, 21, 2, 0)
        property vector4d u_plate: Qt.vector4d(26, 21, 0.9, 3.0)
        property vector4d u_grid: Qt.vector4d(2.25, 41, 9, 10.5)
        property vector4d u_state: Qt.vector4d(0, 0, 0, 0)
        property vector4d u_wave: Qt.vector4d(0, 0.5, 0, 53.2)
        property vector4d u_phases: Qt.vector4d(0.1, 1.7, 3.3, 4.6)
        property vector4d u_scan: Qt.vector4d(0, 0, 0, 1)
        property vector4d u_base: Qt.vector4d(0.86, 0.83, 0.77, 1)
        property vector4d u_core: Qt.vector4d(0.98, 0.96, 0.92, 1)
        property vector4d u_hist0: Qt.vector4d(0, 0, 0, 0)
        property vector4d u_hist1: Qt.vector4d(0, 0, 0, 0)
        property vector4d u_hist2: Qt.vector4d(0, 0, 0, 0)
        property vector4d u_hist3: Qt.vector4d(0, 0, 0, 0)
        fragmentShader: "dot_scope.frag.qsb"
    }
}
