pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours come from matugen (same pipeline as waybar/gtk/kitty/rofi) and live-reload on theme change.
Singleton {
    readonly property color bg: c.bg
    readonly property color pill: c.pill
    readonly property color pillHover: c.pillHover
    readonly property color fill: c.fill
    readonly property color fillText: c.fillText
    readonly property color text: c.text
    readonly property color subtext: c.subtext
    readonly property color accent: c.accent
    // Semantic status colours: Radix Colors step 9 (red / green), nudged toward the active theme so they
    // follow matugen (error hue for red, fill tone for green) instead of being fixed neon hex values.
    readonly property color danger: Qt.tint("#d9444a", Qt.alpha(c.accent, 0.22))
    readonly property color success: Qt.tint("#2f9a64", Qt.alpha(c.fill, 0.08))
    readonly property string font: "SF Pro"
    // Proportional Nerd Font: glyph width == advance, so icons centre properly (the plain/Mono
    // variants overflow or shrink their cell, which shifted icons off-centre)
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"

    // Layout scale (8-pt grid, Apple-style concentric corners: outer = inner + padding)
    readonly property int gap: 10      // between modules
    readonly property int pad: 12      // inside cards
    readonly property int tight: 6     // between rows inside a card
    readonly property int rCard: 20    // cards
    readonly property int rCtl: 10     // inputs, list rows, buttons inside cards (rCard - pad + 2)
    readonly property int btn: 28      // icon buttons
    readonly property int row: 32      // inputs / list rows / small buttons

    FileView {
        path: Quickshell.env("HOME") + "/.cache/matugen/colors-quickshell.json"
        watchChanges: true
        onFileChanged: reload()
        JsonAdapter {
            id: c
            property string bg: "#000000"
            property string pill: "#1c1c1e"
            property string pillHover: "#2a2a2d"
            property string fill: "#ffffff"
            property string fillText: "#000000"
            property string text: "#ffffff"
            property string subtext: "#8e8e93"
            property string accent: "#d71921"
        }
    }
}
