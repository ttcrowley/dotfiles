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
//   arrows / hjkl       -> move the selection       Enter -> go       P -> live preview on/off
//   right-click a card / A -> pin apps to that workspace (their new windows always open there)
Scope {
    id: root

    property bool open: false
    property bool live: false      // live thumbnails (on) or app icons (off); kept while the shell runs
    onOpenChanged: if (open) {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
    }

    // Apps pinned to workspaces (saved to disk, enforced on every new window)
    WorkspaceRules { id: wsRules }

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
            live: root.live
            rules: wsRules
            onCloseRequested: root.open = false
            onLiveToggled: root.live = !root.live
        }
    }
}
