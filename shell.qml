//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Dynamic island. Run: qs -c island
ShellRoot {
    IpcHandler {
        id: ipcRoot
        target: "island"
        signal toggled()
        signal opened(page: string)
        signal shotRequested()
        signal pageToggled(page: string, wasOpen: bool)
        function toggle(): void { toggled() }
        function togglePage(page: string): void { pageToggled(page, Events.panel.endsWith(":" + page)) } // open that page, or close it if it is already showing
        function shot(): void { shotRequested() } // screenshot picker (bound to Print)
        function open(page: string): void { opened(page) } // page: main | wifi | bt | android | calendar | audio | power | shelf
    }
    Component.onCompleted: Hyprland.refreshMonitors() // focusedMonitor is empty until first event otherwise
    Variants {
        model: Quickshell.screens
        Island { required property var modelData; screen: modelData; ipc: ipcRoot }
    }
}
