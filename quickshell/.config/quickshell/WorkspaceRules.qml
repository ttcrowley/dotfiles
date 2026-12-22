import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// Apps pinned to workspaces: "windows of this app always open on that workspace".
//
//   map      workspace key -> list of window classes, e.g. { "2": ["md.obsidian.Obsidian"] }
//            (key = workspace number as text, or the name of a special workspace)
//   saved in ~/.local/state/quickshell-workspace-rules.json (honours $XDG_STATE_HOME)
//
// Enforcement lives here (not in hyprland.lua): on every "openwindow" event whose class is
// pinned, the new window is moved silently (you are not taken there) to its workspace.
// Lives for as long as the shell runs, whether or not the overview is open.
// A pin beats any `workspace = ...` window_rule in hyprland.lua for the same app.
Scope {
    id: root

    property var map: ({})

    readonly property string stateFile:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
        + "/quickshell-workspace-rules.json"

    // ── Queries ──────────────────────────────────────────────
    function classesFor(key): var { return map[String(key)] ?? [] }

    // The workspace key a class is pinned to, or "" (one app, one workspace)
    function workspaceOf(cls: string): string {
        const c = cls.toLowerCase()
        for (const k in map)
            if (map[k].some(x => x.toLowerCase() === c)) return k
        return ""
    }

    // ── Changes ──────────────────────────────────────────────
    function add(key, cls: string): void {
        const lc = cls.toLowerCase()
        const next = {}
        for (const k in map) {
            const kept = map[k].filter(x => x.toLowerCase() !== lc)   // moves it if pinned elsewhere
            if (kept.length) next[k] = kept
        }
        const k = String(key)
        next[k] = (next[k] ?? []).concat([cls])
        commit(next)
    }

    function remove(key, cls: string): void {
        const lc = cls.toLowerCase()
        const next = {}
        for (const k in map) {
            const kept = k === String(key) ? map[k].filter(x => x.toLowerCase() !== lc) : map[k]
            if (kept.length) next[k] = kept
        }
        commit(next)
    }

    // A new object each time, so every binding that reads `map` updates
    function commit(next): void {
        map = next
        file.setText(JSON.stringify(next, null, 2))
    }

    FileView {
        id: file
        path: root.stateFile
        blockLoading: true
        onLoaded: {
            try {
                const d = JSON.parse(file.text())
                if (d && typeof d === "object" && !Array.isArray(d)) root.map = d
            } catch (e) {
                console.warn("WorkspaceRules: bad state file:", e)
            }
        }
        onLoadFailed: err => {}     // first run: no file yet
        onSaveFailed: err => console.warn("WorkspaceRules: could not save:", err)
    }

    // ── Enforcement ──────────────────────────────────────────
    // A window's class is not always known when it opens: Proton/Wine games, Tauri/Electron apps
    // and launchers often map with an empty or provisional class and set the real one a moment
    // later. So a window whose class does not match yet is kept in `fresh` and re-checked against
    // `hyprctl clients -j` (class and initialClass) a few times over the next ~9 seconds.
    property var fresh: ({})            // address ("0x...") -> time it opened
    property int step: 0
    readonly property var delays: [150, 400, 900, 2000, 5000]

    function moveTo(addr: string, key: string): void {
        const ws = key.replace(/["\\]/g, "")
        Quickshell.execDetached(["hyprctl", "dispatch",
            'hl.dsp.window.move({ workspace = "' + ws + '", follow = false, window = "address:' + addr + '" })'])
    }

    function inspect(clients): void {
        const now = Date.now()
        const alive = {}
        for (const c of clients) alive[c.address] = true
        for (const a in fresh) if (!alive[a]) delete fresh[a]
        for (const c of clients) {
            const t = fresh[c.address]
            if (t === undefined) continue
            const key = workspaceOf(c.class ?? "") || workspaceOf(c.initialClass ?? "")
            if (key !== "") {
                if ((c.workspace?.name ?? "") !== key) moveTo(c.address, key)
                delete fresh[c.address]
            } else if (now - t > 9000) {
                delete fresh[c.address]
            }
        }
        if (Object.keys(fresh).length > 0 && step < delays.length) {
            retry.interval = delays[step++]
            retry.restart()
        }
    }

    Timer { id: retry; onTriggered: if (!scan.running) scan.running = true }
    Process {
        id: scan
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.inspect(JSON.parse(text)) } catch (e) { console.warn("WorkspaceRules: bad clients json:", e) }
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name !== "openwindow") return
            const a = ev.parse(4)               // address, workspace, class, title
            const addr = "0x" + a[0]
            const key = root.workspaceOf(a[2] ?? "")
            if (key !== "") {                   // class already known: move right away
                if (a[1] !== key) root.moveTo(addr, key)
                return
            }
            root.fresh[addr] = Date.now()       // class empty or not pinned (yet): look again shortly
            root.step = 0
            retry.interval = root.delays[root.step++]
            retry.restart()
        }
    }
}
