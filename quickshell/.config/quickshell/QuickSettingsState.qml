pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// State and workers behind the quick-settings tiles, shared by every bar instance.
// Both switches start off in each new session on purpose (like a "caffeine" toggle).
Singleton {
    id: root

    // ── Keep awake ──────────────────────────────────────────
    // A Wayland idle inhibitor (hypridle respects it). It has to hang off a window that
    // stays mapped, so it gets a 1 px transparent window on the background layer.
    property bool keepAwake: false

    PanelWindow {
        id: inhibitHost
        visible: true
        implicitWidth: 1
        implicitHeight: 1
        anchors { top: true; left: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "qs-idle-host"
    }
    IdleInhibitor {
        enabled: root.keepAwake
        window: inhibitHost
    }

    // ── Night light ─────────────────────────────────────────
    // Runs hyprsunset while on. If it isn't installed the tile says so and does nothing.
    property bool nightLight: false
    property int nightTemperature: 4500       // Kelvin
    property bool nightAvailable: false

    Process {
        command: ["sh", "-c", "command -v hyprsunset"]
        running: true
        onExited: (code, status) => root.nightAvailable = (code === 0)
    }

    Process {
        id: sunset
        running: root.nightLight && root.nightAvailable
        // pkill first: clears one left over from an earlier shell session
        command: ["sh", "-c", "pkill -x hyprsunset; exec hyprsunset -t " + root.nightTemperature]
        // it died by itself (bad value, no protocol support): flip the tile back off
        onExited: (code, status) => { if (root.nightLight) root.nightLight = false }
    }

    Component.onDestruction: sunset.running = false
}
