import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    // Invisible edge strip that brings the auto-hidden bar back
    Variants {
        model: Quickshell.screens
        BarTrigger {}
    }

    // Native notification daemon (replaces dunst).
    // DND is on only while a Pomodoro focus session is running.
    Notifications {
    topOffset: 8 
    dnd: PomodoroBridge.focusing
}

    // Floating power + notifications bar on the right edge (hover to reveal;
    // qs ipc call powermenu toggle pins it open)
    PowerMenu {}

    // Volume / microphone on-screen display (bottom center of the focused monitor)
    VolumeOsd {}

    // Workspace overview (SUPER+Tab, or: qs ipc call overview toggle)
    Overview {}

    // Keybind option 1 (Hyprland global shortcut). In hyprland.conf:
    //   bind = SUPER, B, global, quickshell:toggleBarOrientation
    GlobalShortcut {
        name: "toggleBarOrientation"
        description: "Toggle the bar between horizontal (top) and vertical (left)"
        onPressed: BarState.toggle()
    }

    // Keybind option 2 (works from any compositor / terminal):
    //   qs ipc call bar toggle
    //   qs ipc call bar vertical
    //   qs ipc call bar horizontal
    IpcHandler {
        target: "bar"
        function toggle(): void     { BarState.toggle() }
        function vertical(): void   { BarState.setVertical() }
        function horizontal(): void { BarState.setHorizontal() }
        // Auto-hide:  qs ipc call bar pin | unpin | togglePin
        function pin(): void        { BarVisibility.setPinned(true) }
        function unpin(): void      { BarVisibility.setPinned(false) }
        function togglePin(): void  { BarVisibility.toggle() }
    }

    // Theme switch (bar and dock both follow):
    //   qs ipc call theme toggle
    //   qs ipc call theme dark
    //   qs ipc call theme light
    IpcHandler {
        target: "theme"
        function toggle(): void { Theme.toggle() }
        function dark(): void   { Theme.setDark(true) }
        function light(): void  { Theme.setDark(false) }
    }
}
