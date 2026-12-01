pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Pomodoro timer (focus / short break / long break) + tasks + focus music.
// Singleton so the countdown keeps running while the popup is closed.
Singleton {
    id: root

    // ── Settings ────────────────────────────────────────────
    property int focusMin: 25
    property int shortBreakMin: 5
    property int longBreakMin: 15
    property int cyclesBeforeLong: 4    // focus sessions before a long break
    property bool autoStartNext: true   // false = stop and wait after each phase ends
    property bool musicOn: true         // play the link while focusing
    property int musicVolume: 60        // 0-100, mpv's own volume (on top of system volume)
    property bool musicMuted: false     // volume icon click
    // yt-dlp cookies so YouTube doesn't ask "sign in to confirm you're not a bot".
    //   "auto"  = find the default Zen profile (~/.config/zen/profiles.ini) on its own
    //   ""      = no cookies
    //   "firefox:/full/path/to/profile" = use exactly this profile
    property string ytCookies: "auto"
    property string detectedCookies: ""
    readonly property string cookiesArg: ytCookies === "auto" ? detectedCookies : ytCookies

    // ── Durations ───────────────────────────────────────────
    function phaseSeconds(p) {
        return (p === "focus" ? focusMin : p === "short" ? shortBreakMin : longBreakMin) * 60
    }

    // Only while idle, so a running session never jumps. Focus moves in steps of 5, breaks of 1.
    function setDuration(which, min) {
        if (mode !== "idle") return
        const step = which === "focus" ? 5 : 1
        const cap = which === "focus" ? 120 : 60
        const m = Math.max(step, Math.min(cap, Math.round(min / step) * step))
        if (which === "focus")      focusMin = m
        else if (which === "short") shortBreakMin = m
        else                        longBreakMin = m
        if (phase === which) remaining = phaseSeconds(phase)
        saveSettings()
    }

    readonly property string settingsPath:
        (Quickshell.env("XDG_STATE_HOME") ?? (Quickshell.env("HOME") + "/.local/state"))
        + "/quickshell-pomodoro-settings.json"

    function saveSettings() {
        settingsFile.setText(JSON.stringify({
            focusMin: focusMin, shortBreakMin: shortBreakMin, longBreakMin: longBreakMin
        }))
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                const clamp = (v, step, cap, def) =>
                    typeof v === "number" ? Math.max(step, Math.min(cap, Math.round(v / step) * step)) : def
                root.focusMin = clamp(d.focusMin, 5, 120, root.focusMin)
                root.shortBreakMin = clamp(d.shortBreakMin, 1, 60, root.shortBreakMin)
                root.longBreakMin = clamp(d.longBreakMin, 1, 60, root.longBreakMin)
                if (!root.started && !root.running) root.remaining = root.phaseSeconds(root.phase)
            } catch (e) {}
        }
    }

    // ── Tasks ───────────────────────────────────────────────
    // [{ text: "...", target: 3, count: 0 }]  — done when count >= target
    property var tasks: []
    property int pickedTask: -1   // task the user clicked as current (-1 = automatic)

    // Picked task if it's still open, otherwise the first unfinished one (-1 if none)
    readonly property int currentTask: {
        const p = pickedTask
        if (p >= 0 && p < tasks.length && tasks[p].count < tasks[p].target) return p
        return tasks.findIndex(t => t.count < t.target)
    }
    readonly property int tasksDone: tasks.filter(t => t.count >= t.target).length

    // Same file the old widget used, so your existing tasks carry over
    readonly property string tasksPath:
        (Quickshell.env("XDG_STATE_HOME") ?? (Quickshell.env("HOME") + "/.local/state"))
        + "/quickshell-pomodoro-tasks.json"

    function saveTasks() { taskFile.setText(JSON.stringify(tasks)) }

    function addTask(text, target) {
        const t = (text ?? "").trim()
        if (t === "") return
        tasks = tasks.concat([{ text: t, target: Math.max(1, target ?? 1), count: 0 }])
        saveTasks()
    }

    function pickTask(i) { pickedTask = i }

    function updateTask(i, text, target) {
        const s = (text ?? "").trim()
        if (s === "" || i < 0 || i >= tasks.length) return
        const t = tasks.slice()
        t[i] = { text: s, target: Math.max(1, Math.round(target)), count: t[i].count }
        tasks = t
        saveTasks()
    }

    // Checkbox: finish the task now, or reset it if it was already finished
    function toggleTask(i) {
        const t = tasks.slice()
        const x = t[i]
        t[i] = { text: x.text, target: x.target, count: x.count >= x.target ? 0 : x.target }
        tasks = t
        saveTasks()
    }

    function removeTask(i) {
        const t = tasks.slice()
        t.splice(i, 1)
        pickedTask = -1
        tasks = t
        saveTasks()
    }

    function clearDoneTasks() {
        pickedTask = -1
        tasks = tasks.filter(t => t.count < t.target)
        saveTasks()
    }

    // A finished focus session counts toward the current task; reaching its
    // target checks it, and the next unfinished task becomes current.
    function completeCurrentTask() {
        const i = currentTask
        if (i < 0) return
        const t = tasks.slice()
        t[i] = { text: t[i].text, target: t[i].target, count: t[i].count + 1 }
        tasks = t
        saveTasks()
    }

    FileView {
        id: taskFile
        path: root.tasksPath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                if (Array.isArray(d))
                    root.tasks = d.map(t => ({
                        text: t.text,
                        target: t.target ?? 1,
                        count: t.count ?? (t.done ? 1 : 0)
                    }))
            } catch (e) {}
        }
    }

    // ── Timer state ─────────────────────────────────────────
    // "phase" + "running" are read by shell.qml for Do Not Disturb (focus only).
    property string phase: "focus"       // "focus" | "short" | "long"
    property bool running: false
    property bool started: false         // a phase is in progress (running or paused)
    property int remaining: 25 * 60      // seconds
    property int completed: 0            // finished focus sessions
    property double endAt: 0             // ms timestamp, so the timer never drifts

    readonly property int total: phaseSeconds(phase)
    // "idle" (not started) | "running" | "paused"
    readonly property string mode: running ? "running" : (started ? "paused" : "idle")

    readonly property real fractionLeft: total > 0 ? remaining / total : 0
    readonly property real progress: 1 - fractionLeft
    readonly property string timeText: fmt(remaining)
    readonly property string phaseLabel: phase === "focus" ? "FOCUS"
                                       : phase === "short" ? "SHORT BREAK" : "LONG BREAK"

    function fmt(s: int): string {
        const m = Math.floor(s / 60), r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    function notify(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Pomodoro", title, body])
    }

    // ── Controls ────────────────────────────────────────────
    function start(): void {
        if (running) return
        if (remaining <= 0) remaining = phaseSeconds(phase)
        endAt = Date.now() + remaining * 1000
        started = true
        running = true
    }

    function pause(): void {
        if (!running) return
        remaining = Math.max(1, Math.ceil((endAt - Date.now()) / 1000))
        running = false
    }

    function resume(): void { start() }
    function toggle(): void { running ? pause() : start() }

    // Back to a fresh focus session (and the cycle count to zero)
    function reset(): void {
        running = false
        started = false
        phase = "focus"
        completed = 0
        remaining = phaseSeconds("focus")
        stopPlayer()
    }

    // Jump to the next phase without counting it as a finished session
    function skip(): void { advance(false) }

    function tick(): void {
        if (!running) return
        const ms = endAt - Date.now()
        if (ms <= 0) advance(true)
        else remaining = Math.ceil(ms / 1000)
    }

    // focus -> short break (long every `cyclesBeforeLong` sessions) -> focus -> ...
    function advance(finished) {
        const wasFocus = phase === "focus"
        if (wasFocus && finished) { completed++; completeCurrentTask() }
        phase = wasFocus
            ? (finished && completed % cyclesBeforeLong === 0 ? "long" : "short")
            : "focus"
        remaining = phaseSeconds(phase)

        if (finished) {
            if (phase === "focus")      notify("Break over", "Back to focus — " + focusMin + " min")
            else if (phase === "long")  notify("Focus complete", "Long break — " + longBreakMin + " min")
            else                        notify("Focus complete", "Short break — " + shortBreakMin + " min")
            if (!autoStartNext) running = false
        }
        if (running) endAt = Date.now() + remaining * 1000
        started = running
    }

    Timer {
        interval: 200
        running: root.running
        repeat: true
        onTriggered: root.tick()
    }

    // ── Music ───────────────────────────────────────────────
    property string link: ""
    property string linkError: ""
    property string musicError: ""
    property bool stopping: false        // we asked mpv to quit
    property bool restartPending: false  // start mpv again once it exits

    readonly property string sock: (Quickshell.env("XDG_RUNTIME_DIR") ?? "/tmp") + "/qs-pomodoro-mpv.sock"
    readonly property bool wantPlaying: running && phase === "focus" && musicOn && link !== ""
    readonly property bool playing: wantPlaying && player.running && !stopping

    onWantPlayingChanged: syncMusic()

    // Remember link / volume / on-off between sessions
    readonly property string musicPath:
        (Quickshell.env("XDG_STATE_HOME") ?? (Quickshell.env("HOME") + "/.local/state"))
        + "/quickshell-pomodoro-music.json"

    function saveMusic() {
        musicFile.setText(JSON.stringify({
            link: link, volume: musicVolume, musicOn: musicOn, muted: musicMuted
        }))
    }

    FileView {
        id: musicFile
        path: root.musicPath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                root.link = d.link ?? ""
                root.musicVolume = Math.max(0, Math.min(100, d.volume ?? 60))
                root.musicOn = d.musicOn ?? true
                root.musicMuted = d.muted ?? false
            } catch (e) {}
        }
    }

    function setMusicOn(on) { musicOn = on; saveMusic() }

    function isYoutube(u) {
        return /^https?:\/\/(www\.|m\.|music\.)?(youtube\.com|youtu\.be)\//.test(u)
    }

    // YouTube link currently in the clipboard ("" if there isn't one). The UI polls it
    // only while the submenu is open.
    property string clipLink: ""
    function pollClipboard() { if (!clipProc.running) clipProc.running = true }
    function addClipboardLink() { if (clipLink !== "") submitLink(clipLink) }

    Process {
        id: clipProc
        command: ["wl-paste", "-n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const u = this.text.trim()
                root.clipLink = root.isYoutube(u) ? u : ""
            }
        }
    }

    function submitLink(raw) {
        const u = (raw ?? "").trim()
        if (u === "") { linkError = "Clipboard is empty"; return false }
        if (!isYoutube(u)) {
            linkError = "Not a YouTube link"
            return false
        }
        linkError = ""
        musicError = ""
        if (u === link) return true

        link = u
        saveMusic()
        if (player.running) {
            // Restart with the new link (onExited picks it up)
            restartPending = true
            stopping = true
            player.running = false
        } else if (wantPlaying) {
            startPlayer()
        }
        return true
    }

    function clearLink() {
        link = ""
        linkError = ""
        musicError = ""
        saveMusic()
        stopPlayer()
    }

    function paste() { pasteProc.running = true }

    function setMuted(m) {
        musicMuted = m
        if (player.running && !stopping) mpvSet("mute", m)
        saveMusic()
    }

    function setVolume(v) {
        if (musicMuted) setMuted(false)       // touching the slider unmutes
        musicVolume = Math.max(0, Math.min(100, Math.round(v)))
        if (!volTimer.running) volTimer.start()   // throttle: don't spawn socat on every pixel
    }

    function startPlayer() {
        if (player.running || link === "") return
        musicError = ""
        // No --no-terminal: errors must reach stderr so the widget can show the real reason
        const cmd = ["mpv", "--no-video", "--force-window=no", "--msg-level=all=error",
                     "--loop-playlist=inf", "--ytdl-format=bestaudio/best"]
        if (cookiesArg !== "") cmd.push("--ytdl-raw-options=cookies-from-browser=" + cookiesArg)
        cmd.push("--volume=" + musicVolume, "--mute=" + (musicMuted ? "yes" : "no"), "--input-ipc-server=" + sock, "--", link)
        player.command = cmd
        player.running = true
    }

    function stopPlayer() {
        restartPending = false
        if (player.running) {
            stopping = true
            player.running = false
        }
    }

    function mpvSet(prop, value) {
        const msg = JSON.stringify({ command: ["set_property", prop, value] })
        Quickshell.execDetached([
            "sh", "-c", "printf '%s\\n' \"$1\" | socat - \"$2\"", "sh", msg, sock
        ])
    }

    function syncMusic() {
        if (wantPlaying) {
            if (stopping)            restartPending = true
            else if (player.running) mpvSet("pause", false)
            else                     startPlayer()
        } else if (player.running && !stopping) {
            mpvSet("pause", true)
        }
    }

    Timer {
        id: volTimer
        interval: 100
        onTriggered: {
            if (player.running && !root.stopping) root.mpvSet("volume", root.musicVolume)
            root.saveMusic()
        }
    }

    Process {
        id: player
        stderr: StdioCollector { id: playerErr }
        onExited: (code, status) => {
            const intentional = root.stopping
            root.stopping = false
            if (!intentional && code !== 0) {
                const lines = playerErr.text.trim().split("\n")
                root.musicError = lines[lines.length - 1] || "mpv failed"
            }
            if (root.restartPending) {
                root.restartPending = false
                if (root.wantPlaying) root.startPlayer()
            }
        }
    }

    Process {
        id: pasteProc
        command: ["wl-paste", "-n"]
        stdout: StdioCollector {
            onStreamFinished: root.submitLink(this.text)
        }
    }

    // Finds the default Zen profile so cookies keep working after a reinstall / new profile
    Process {
        id: zenProfile
        running: root.ytCookies === "auto"
        command: ["sh", "-c", `
d="$HOME/.config/zen"
p=$(awk -F= '/^\\[Install/{i=1;next} /^\\[/{i=0} i&&/^Default=/{print $2; exit}' "$d/profiles.ini" 2>/dev/null)
if [ -n "$p" ]; then printf '%s/%s' "$d" "$p"; else ls -d "$d"/*"Default (release)" 2>/dev/null | head -n1 | tr -d '\\n'; fi
`]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = this.text.trim()
                if (path !== "") root.detectedCookies = "firefox:" + path
            }
        }
    }
}
