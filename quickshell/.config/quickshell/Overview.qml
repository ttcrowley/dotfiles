import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Workspace overview: SUPER+Tab (qs ipc call overview toggle).
// A card per workspace with live thumbnails of its windows, ordered left to right the way the
// scrolling layout lays them out.
//   click a window      -> focus it
//   middle-click / x    -> close it
//   drag onto a card    -> move it to that workspace
//   click a card        -> switch to that workspace
//   1-9                 -> jump to workspace N     Esc / Tab / click outside -> close
Scope {
    id: root

    property bool open: false
    onOpenChanged: if (open) {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
    }

    // Hyprland only keeps its window list filled while something observes it
    Instantiator {
        model: Hyprland.toplevels
        delegate: QtObject {}
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.open = !root.open }
        function open(): void { root.open = true }
        function close(): void { root.open = false }
    }

    // One window per screen; only the focused monitor shows it
    Variants {
        model: Quickshell.screens

        OverviewView {
            open: root.open
            onCloseRequested: root.open = false
        }
    }
}
