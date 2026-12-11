pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Bar auto-hide state.
//   pinned = true   bar is permanent (reserves space, never hides)
//   pinned = false  bar auto-hides and slides in when the mouse touches the screen edge
// Saved to ~/.local/state/quickshell-bar-pinned (honours $XDG_STATE_HOME).
Singleton {
    id: root

    property bool pinned: false

    // Popups/menus that must keep the bar visible while open: they add 1 while
    // open and take it back when closed (see NotificationBell.qml).
    property int holdCount: 0

    // True while the mouse is on the invisible edge strip (see BarTrigger.qml)
    property bool edgeHovered: false

    function setPinned(v: bool): void {
        pinned = v
        file.setText(v ? "pinned" : "auto")
    }
    function toggle(): void { setPinned(!pinned) }

    readonly property string stateFile:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
        + "/quickshell-bar-pinned"

    FileView {
        id: file
        path: root.stateFile
        blockLoading: true      // read before the first frame
        // No file yet (first run): stays auto-hide.
        onLoaded: root.pinned = file.text().trim() === "pinned"
        onSaveFailed: err => console.warn("BarVisibility: could not save:", err)
    }
}
