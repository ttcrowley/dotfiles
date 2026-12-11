pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Read-only view of the Pomodoro that now lives in the study app. The app rewrites a small
// JSON file whenever the timer changes; this just watches it (no polling, no processes).
// Drop it next to Theme.qml.
Singleton {
    id: root

    readonly property string path:
        (Quickshell.env("XDG_STATE_HOME") ?? (Quickshell.env("HOME") + "/.local/state"))
        + "/study-pomodoro.json"

    property string phase: "focus"        // "focus" | "short" | "long"
    property bool running: false
    property double endAt: 0              // ms since epoch
    property double now: Date.now()

    // Do Not Disturb: a focus phase is running. The end time is a safety net: if the app
    // dies mid-focus the state file goes stale, and DND ends when the phase would have.
    readonly property bool focusing: running && phase === "focus" && now < endAt + 2000

    FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text())
                root.phase = d.phase ?? "focus"
                root.running = d.running === true
                root.endAt = d.endAt ?? 0
                root.now = Date.now()
            } catch (e) { /* half-written file: the next change fixes it */ }
        }
    }

    // re-evaluates `focusing` when the end time passes
    Timer {
        interval: 5000
        repeat: true
        running: root.running
        onTriggered: root.now = Date.now()
    }
}
