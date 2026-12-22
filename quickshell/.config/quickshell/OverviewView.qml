import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

// The overview on one screen (see Overview.qml for what it does).
//
// Layout (all sizes scale with the screen height, designed at 1080p):
//   header        weekday + date | time | "Workspace N" (N in the accent color, the number rolls)
//   middle        the workspaces as a grid of cards, 3 per row: the selected one is a little bigger
//                 with a pop border and glow; empty ones show their number
//   bottom        live-preview switch | monitor name | key hints
//   background    Theme.bg at partial opacity; the blur comes from a Hyprland layer rule on the
//                 "qs-overview" namespace (see the CHANGELOG)
// Closing stays instant on purpose: it also tears down every live capture at once.
PanelWindow {
    id: win

    required property var modelData
    property bool open: false
    property bool live: false           // live thumbnails (true) or app icons (false); owned by Overview.qml
    signal closeRequested()
    signal liveToggled()
    required property var rules         // WorkspaceRules, owned by Overview.qml

    screen: modelData

    // keyboard: start on the workspace you are on, with the slider already there
    onOpenChanged: {
        if (open) { ovr.sel = ovr.activeIndex(); ovr.lastPtr = null }
        else ovr.pinOpen = false
    }

    readonly property bool onFocusedScreen:
        Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name === modelData.name : true

    // stays mapped until the fade-in state is gone (closing is instant, see ovr.opacity)
    visible: onFocusedScreen && (open || ovr.opacity > 0.01)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-overview"
    WlrLayershell.keyboardFocus: (open && onFocusedScreen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: ovr
        anchors.fill: parent
        focus: true

        // fades in; closing is instant, which also tears down every live capture at once
        opacity: win.open ? 1 : 0
        Behavior on opacity {
            enabled: win.open
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        // Intro: 0 -> 1 with a little overshoot when opening (header and bottom row ride on it)
        property real intro: win.open ? 1 : 0
        Behavior on intro {
            enabled: win.open
            NumberAnimation { duration: Theme.animSlow + 120; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }

        // ── Drag state (a window being carried to another card) ─────────────
        property var dragWin: null          // HyprlandToplevel
        property real dragX: 0
        property real dragY: 0
        property var dropCard: null         // card under the cursor while dragging

        // ── Data ────────────────────────────────────────────────────────────
        // Windows of one workspace (number = id, string = special workspace name),
        // sorted left to right, then top to bottom.
        function windowsFor(key) {
            const list = Array.from(Hyprland.toplevels.values).filter(t => {
                const w = t.workspace
                if (!w) return false
                return typeof key === "number" ? w.id === key : w.name === key
            })
            list.sort((a, b) => {
                const ax = a.lastIpcObject?.at?.[0] ?? 0
                const bx = b.lastIpcObject?.at?.[0] ?? 0
                if (ax !== bx) return ax - bx
                return (a.lastIpcObject?.at?.[1] ?? 0) - (b.lastIpcObject?.at?.[1] ?? 0)
            })
            return list
        }

        // Workspaces 1-4 always, any other numbered one that exists on this monitor, and a
        // card for each special workspace that has windows.
        // Always show workspaces 1..minWorkspaces (empty ones show their number); more appear when used
        readonly property int minWorkspaces: 6
        function buildEntries() {
            const mon = Hyprland.focusedMonitor?.name
            const ids = []
            for (let i = 1; i <= minWorkspaces; i++) ids.push(i)
            const specials = []
            for (const w of Array.from(Hyprland.workspaces.values)) {
                if (w.id > 0) {
                    if ((!mon || w.monitor?.name === mon) && ids.indexOf(w.id) === -1) ids.push(w.id)
                } else if (windowsFor(w.name).length > 0) {
                    specials.push(w.name)
                }
            }
            ids.sort((a, b) => a - b)
            const out = ids.map(id => ({ key: id, target: String(id), label: String(id) }))
            for (const n of specials) out.push({ key: n, target: n, label: n.replace("special:", "") })
            return out
        }

        readonly property var entries: win.open ? buildEntries() : []

        // ── Keyboard selection (index into entries) ─────────────────────────
        property int sel: 0
        function activeIndex() {
            const fw = Hyprland.focusedWorkspace
            if (!fw) return 0
            const i = buildEntries().findIndex(e => typeof e.key === "number" ? fw.id === e.key : fw.name === e.key)
            return i < 0 ? 0 : i
        }
        // The mouse only counts as "moved" when the pointer really travelled (> 2 px since the last
        // time it counted). Cards that scale or appear under a resting pointer make Qt send position
        // events too; those must not steal the keyboard selection back.
        property var lastPtr: null
        function pointerMoved(item, mx, my) {
            const p = item.mapToItem(ovr, mx, my)
            if (!lastPtr) { lastPtr = p; return false }      // first sample after opening: just remember
            if (Math.abs(p.x - lastPtr.x) <= 2 && Math.abs(p.y - lastPtr.y) <= 2) return false
            lastPtr = p
            return true
        }
        function moveSel(delta) {
            if (n <= 0) return
            sel = Math.max(0, Math.min(n - 1, Math.min(sel, n - 1) + delta))
        }
        // The Repeater gets only the keys (numbers / strings diff by value), so the cards are not
        // rebuilt, and their entrance animation not replayed, whenever Hyprland reports a change.
        readonly property var entryKeys: entries.map(e => e.key)
        function entryFor(key) {
            return entries.find(e => e.key === key)
                ?? ({ key: key, target: String(key), label: String(key) })
        }

        // ── Sizing (u = 1 at 1080p) ─────────────────────────────────────────
        readonly property real u: Math.max(0.5, height / 1080)
        readonly property real mx: width * 0.073                    // side margin
        readonly property real bgOpacity: 0.74                      // background strength (blur shows through)
        readonly property int n: entries.length
        readonly property real aspect: (width > 0 && height > 0) ? width / height : 16 / 9

        // The grid: 3 columns, as many rows as needed, between the header and the bottom row.
        readonly property int cols: 3
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real gap: 22 * u
        readonly property real gridTop: 235 * u
        readonly property real gridSpace: height - 215 * u - gridTop
        readonly property real cardW: (width - mx * 2 - gap * (cols - 1)) / cols
        readonly property real cardH: Math.min(cardW / aspect, (gridSpace - gap * (rows - 1)) / rows)
        readonly property real gridY: gridTop + (gridSpace - (rows * cardH + (rows - 1) * gap)) / 2

        // What the header shows for the selected workspace: "1", or the name of a special one
        readonly property string selLabel: {
            const e = entries[Math.min(sel, n - 1)]
            return e ? e.label : ""
        }

        // App icon of a window (used when the live preview is off)
        function iconFor(t) {
            const cls = t.lastIpcObject?.class || t.wayland?.appId || ""
            if (cls === "") return ""
            const e = DesktopEntries.heuristicLookup(cls)
            return Quickshell.iconPath(e?.icon ?? cls.toLowerCase(), true)
        }

        // ── Pin panel: apps that always open on a workspace ─────────────────
        property bool pinOpen: false
        property string pinMode: "pins"     // "pins" (the pinned apps) | "add" (the app picker)
        property var pinEntry: null         // the workspace entry the panel is for
        property real pinCx: 0              // center of its card: the panel grows from there
        property real pinCy: 0
        property string pinQuery: ""
        property string pinHover: ""        // name of the tile under the mouse (caption)

        function iconForClass(cls) {
            if (!cls) return ""
            const e = DesktopEntries.heuristicLookup(cls)
            return Quickshell.iconPath(e?.icon ?? cls.toLowerCase(), true)
        }
        function nameForClass(cls) {
            return DesktopEntries.heuristicLookup(cls)?.name ?? cls
        }

        function openPins(slot) {
            const p = slot.mapToItem(ovr, slot.width / 2, slot.height / 2)
            pinEntry = slot.entry
            pinCx = p.x
            pinCy = p.y
            sel = slot.index
            pinMode = "pins"
            pinQuery = ""
            pinHover = ""
            pinOpen = true
        }
        function closePins() {
            pinOpen = false
            ovr.forceActiveFocus()
        }

        // Candidates for the picker: apps with a window open right now first (their class is
        // exactly what Hyprland reports), then every installed app. Filtered by the search.
        function pickerItems(query) {
            const q = query.trim().toLowerCase()
            const out = []
            const seenCls = {}
            const seenId = {}
            for (const t of Array.from(Hyprland.toplevels.values)) {
                const cls = t.lastIpcObject?.class || t.wayland?.appId || ""
                if (cls === "" || seenCls[cls.toLowerCase()]) continue
                seenCls[cls.toLowerCase()] = true
                const e = DesktopEntries.heuristicLookup(cls)
                if (e) seenId[e.id] = true
                out.push({ cls: cls, name: e?.name ?? cls, icon: iconForClass(cls), open: true })
            }
            for (const e of Array.from(DesktopEntries.applications.values)) {
                if (e.noDisplay || seenId[e.id]) continue
                const cls = e.startupClass || e.id
                if (seenCls[cls.toLowerCase()]) continue
                seenCls[cls.toLowerCase()] = true
                const own = e.icon ? Quickshell.iconPath(e.icon, true) : ""
                out.push({ cls: cls, name: e.name, icon: own || iconForClass(cls), open: false })
            }
            const list = q === "" ? out : out.filter(x =>
                x.name.toLowerCase().indexOf(q) !== -1 || x.cls.toLowerCase().indexOf(q) !== -1)
            list.sort((a, b) => (a.open !== b.open) ? (a.open ? -1 : 1) : a.name.localeCompare(b.name))
            // escape hatch: pin whatever class was typed (see it with: hyprctl clients | grep class)
            const raw = query.trim()
            if (raw !== "" && !list.some(x => x.cls.toLowerCase() === q))
                list.push({ cls: raw, name: "Use \"" + raw + "\" as window class", icon: iconForClass(raw), open: false, custom: true })
            return list
        }

        // Picking an app pins it here, or unpins it if it already is; then back to the tiles
        function pinPick(item) {
            if (!pinEntry) return
            const lc = item.cls.toLowerCase()
            const here = win.rules.classesFor(pinEntry.key).some(c => c.toLowerCase() === lc)
            if (here) win.rules.remove(pinEntry.key, item.cls)
            else win.rules.add(pinEntry.key, item.cls)
            pinMode = "pins"
            ovr.forceActiveFocus()
        }

        // ── Actions ─────────────────────────────────────────────────────────
        function hexAddress(t) {
            return t.address.startsWith("0x") ? t.address : "0x" + t.address
        }

        function dispatchLua(expr) {
            Quickshell.execDetached(["hyprctl", "dispatch", expr])
        }

        // Actions that end with the overview closing (go to a workspace, focus a window).
        // Closing the overview releases its exclusive keyboard focus, and Hyprland then hands
        // focus back to the window that had it before, which undoes a focus or workspace change
        // made at the same moment. So: close first, dispatch a moment later.
        property string pendingExpr: ""
        function afterClose(expr) {
            pendingExpr = expr
            win.closeRequested()
            afterCloseTimer.restart()
        }
        Timer {
            id: afterCloseTimer
            interval: 120
            onTriggered: {
                if (ovr.pendingExpr !== "") ovr.dispatchLua(ovr.pendingExpr)
                ovr.pendingExpr = ""
            }
        }

        // Closes the overview, then switches workspace
        function gotoEntry(entry) {
            if (typeof entry.key === "number")
                afterClose('hl.dsp.focus({ workspace = "' + entry.target + '" })')
            else
                afterClose('hl.dsp.workspace.toggle_special("' + entry.target.replace("special:", "") + '")')
        }

        // Closes the overview, then focuses the window (Hyprland also switches to its workspace)
        function focusWindow(t) {
            if (t.address) {
                afterClose('hl.dsp.focus({ window = "address:' + hexAddress(t) + '" })')
            } else {
                // address not reported yet: fall back to the Wayland activate request
                win.closeRequested()
                if (t.wayland) t.wayland.activate()
            }
        }

        function closeWindow(t) {
            if (t.wayland) t.wayland.close()
        }

        function moveWindow(t, entry) {
            // follow = false: the window moves, you stay in the overview
            dispatchLua('hl.dsp.window.move({ workspace = "' + entry.target
                        + '", follow = false, window = "address:' + hexAddress(t) + '" })')
            refreshSoon.restart()
        }

        function cardAt(px, py) {
            for (let i = 0; i < cards.count; i++) {
                const c = cards.itemAt(i)
                if (!c) continue
                const p = c.mapFromItem(ovr, px, py)
                if (p.x >= 0 && p.y >= 0 && p.x < c.width && p.y < c.height) return c
            }
            return null
        }

        function finishDrag() {
            const t = dragWin
            const card = dropCard
            dragWin = null
            dropCard = null
            if (!t || !card) return
            const k = card.entry.key
            const same = t.workspace && (typeof k === "number" ? t.workspace.id === k : t.workspace.name === k)
            if (!same) moveWindow(t, card.entry)
        }

        // Windows open / close / move: ask Hyprland for fresh positions shortly after
        Timer { id: refreshSoon; interval: 200; onTriggered: Hyprland.refreshToplevels() }
        Connections {
            target: Hyprland
            function onRawEvent(ev) {
                if (win.open && ["openwindow", "closewindow", "movewindowv2"].indexOf(ev.name) !== -1)
                    refreshSoon.restart()
            }
        }

        Keys.onPressed: (event) => {
            const k = event.key
            if (pinOpen) {      // the pin panel owns the keyboard (the search box handles its own keys)
                if (k === Qt.Key_Escape) {
                    if (pinMode === "add") { pinMode = "pins"; ovr.forceActiveFocus() }
                    else closePins()
                }
                event.accepted = true
                return
            }
            if (k === Qt.Key_Escape || k === Qt.Key_Tab) {
                win.closeRequested()
            } else if (k >= Qt.Key_1 && k <= Qt.Key_9) {
                const id = k - Qt.Key_0
                ovr.gotoEntry({ key: id, target: String(id) })
            } else if (k === Qt.Key_Left || k === Qt.Key_H) {
                moveSel(-1)
            } else if (k === Qt.Key_Right || k === Qt.Key_L) {
                moveSel(1)
            } else if (k === Qt.Key_Up || k === Qt.Key_K) {
                moveSel(-cols)
            } else if (k === Qt.Key_Down || k === Qt.Key_J) {
                moveSel(cols)
            } else if (k === Qt.Key_Home) {
                sel = 0
            } else if (k === Qt.Key_End) {
                sel = Math.max(0, n - 1)
            } else if (k === Qt.Key_P) {
                win.liveToggled()
            } else if (k === Qt.Key_A) {
                const c = cards.itemAt(Math.min(sel, n - 1))
                if (c) openPins(c)
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                const e = entries[Math.min(sel, n - 1)]
                if (e) gotoEntry(e)
            }
            event.accepted = true
        }

        // ── Small pieces ────────────────────────────────────────────────────
        SystemClock { id: clock; precision: SystemClock.Minutes }
        function cap(s) { return s.length ? s.charAt(0).toUpperCase() + s.slice(1) : s }
        readonly property string weekday: cap(Qt.formatDate(clock.date, "dddd").split("-")[0])
        readonly property string dateText: Qt.formatDate(clock.date, "d") + " de " + cap(Qt.formatDate(clock.date, "MMM").replace(".", ""))

        // ── Background: Theme.bg with opacity (the blur is a Hyprland layer rule) ──
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.bg, ovr.bgOpacity)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: win.closeRequested()
            onWheel: wheel => ovr.moveSel(wheel.angleDelta.y > 0 ? -1 : 1)
        }

        // ── Header: weekday + date | time | selected workspace ──────────────
        Item {
            id: header
            x: ovr.mx
            width: ovr.width - ovr.mx * 2
            height: 90 * ovr.u
            y: 150 * ovr.u - height / 2 + (1 - Math.min(1, ovr.intro)) * -24 * ovr.u
            opacity: Math.min(1, ovr.intro * 2)

            // left: weekday (bold) with the date next to it (quiet)
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 22 * ovr.u
                Text {
                    id: weekdayText
                    text: ovr.weekday
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: Math.round(56 * ovr.u); weight: Font.Bold }
                }
                Text {
                    anchors.baseline: weekdayText.baseline
                    text: ovr.dateText
                    color: Theme.fg
                    opacity: 0.45
                    font { family: Theme.font; pixelSize: Math.round(28 * ovr.u); weight: Font.Normal }
                }
            }

            // center: time
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(clock.date, "hh:mm")
                color: Theme.fg
                opacity: 0.6
                font { family: Theme.font; pixelSize: Math.round(52 * ovr.u); weight: Font.DemiBold }
            }

            // right: "Workspace" + the selected one in the accent color; the number rolls
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14 * ovr.u
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Workspace"
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: Math.round(40 * ovr.u); weight: Font.Medium }
                }
                RollNumber {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(1, ovr.selLabel.length) * 26 * ovr.u
                    height: 40 * ovr.u * 1.4
                    text: ovr.selLabel
                    pixelSize: Math.round(40 * ovr.u)
                    color: Theme.pop
                }
            }
        }

        // ── Workspace cards: a grid; the selected one is a little bigger and glows ──
        Repeater {
            id: cards
            model: ScriptModel { values: ovr.entryKeys }

            delegate: Item {
                id: slot
                required property var modelData
                required property int index
                readonly property var entry: ovr.entryFor(modelData)
                readonly property var wins: win.open ? ovr.windowsFor(entry.key) : []
                readonly property bool isDrop: ovr.dropCard === slot

                // selection amount 0..1, eased: drives the border, the glow and the size
                property real selK: index === ovr.sel ? 1 : 0
                Behavior on selK { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                z: selK

                width: ovr.cardW
                height: ovr.cardH
                x: ovr.mx + (index % ovr.cols) * (ovr.cardW + ovr.gap)
                y: ovr.gridY + Math.floor(index / ovr.cols) * (ovr.cardH + ovr.gap)

                // entrance: cards grow in one after another
                property real appear: 0
                Component.onCompleted: appear = 1
                Behavior on appear {
                    SequentialAnimation {
                        PauseAnimation { duration: Math.max(0, slot.index) * 40 }
                        NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
                    }
                }
                // a drop target swells a little
                property real lift: isDrop ? 1.03 : 1
                Behavior on lift { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

                opacity: Math.min(1, appear * 2.2) * (0.86 + 0.14 * selK)
                transform: Scale {
                    origin.x: slot.width / 2
                    origin.y: slot.height / 2
                    xScale: (0.94 + 0.06 * slot.appear) * slot.lift * (1 + 0.03 * slot.selK)
                    yScale: (0.94 + 0.06 * slot.appear) * slot.lift * (1 + 0.03 * slot.selK)
                }

                SoftCard {
                    id: card
                    anchors.fill: parent
                    radius: 24 * ovr.u
                    depth: 1 + 0.7 * slot.selK
                    // the selected card glows in the pop color
                    shadowTint: Qt.tint(Theme.shadowColor, Qt.alpha(Theme.pop, slot.selK))
                    shadowStrength: 1 + 1.6 * slot.selK

                    // pop border on the selected card; a light one on the card a window is dropped on
                    Rectangle {
                        anchors.fill: parent
                        radius: card.radius
                        color: "transparent"
                        border.width: Math.max(2, 2.5 * ovr.u)
                        border.color: slot.isDrop ? Theme.fg : Theme.pop
                        opacity: slot.isDrop ? 1 : slot.selK
                    }

                    // click the card (not a window): go to that workspace. Moving the mouse over a card
                    // selects it, so the keyboard and the mouse share one cursor.
                    MouseArea {
                        id: cardArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: mouse => { if (ovr.pointerMoved(cardArea, mouse.x, mouse.y)) ovr.sel = slot.index }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) ovr.openPins(slot)
                            else ovr.gotoEntry(slot.entry)
                        }
                    }

                    // empty workspace: its number, big and quiet
                    Text {
                        anchors.centerIn: parent
                        visible: slot.wins.length === 0
                        text: slot.entry.label
                        color: Theme.fg
                        opacity: 0.22 + 0.18 * slot.selK
                        font { family: Theme.font; pixelSize: Math.round(110 * ovr.u); weight: Font.Bold }
                    }

                    // windows: live thumbnails, or just the app icons
                    Grid {
                        id: thumbs
                        x: 14 * ovr.u
                        y: 14 * ovr.u
                        spacing: 8 * ovr.u

                        readonly property int tc: slot.wins.length <= 1 ? 1 : slot.wins.length <= 4 ? 2 : 3
                        readonly property int tr: Math.max(1, Math.ceil(slot.wins.length / tc))
                        readonly property real cw: (card.width - 28 * ovr.u - (tc - 1) * spacing) / tc
                        readonly property real ch: (card.height - 28 * ovr.u - (tr - 1) * spacing) / tr
                        columns: tc

                        Repeater {
                            model: slot.wins

                            delegate: Item {
                                id: cell
                                required property var modelData     // a HyprlandToplevel
                                readonly property bool isDragged: ovr.dragWin === modelData

                                width: thumbs.cw
                                height: thumbs.ch
                                opacity: isDragged ? 0.35 : 1
                                scale: (cellArea.pressed && !cellArea.dragging) ? 0.98 : (cellArea.containsMouse ? 1.02 : 1)
                                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                                Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    id: frame
                                    anchors.fill: parent
                                    radius: 12 * ovr.u
                                    color: Theme.trough
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.border, cellArea.containsMouse ? 0.9 : 0.45)
                                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                                    // live preview (only created while the switch is on)
                                    Loader {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        active: win.live
                                        sourceComponent: ClippingRectangle {
                                            radius: frame.radius - 1
                                            color: "transparent"

                                            // letterboxed: keeps the window's own aspect ratio
                                            ScreencopyView {
                                                id: sc
                                                anchors.centerIn: parent
                                                captureSource: cell.modelData.wayland
                                                live: true
                                                readonly property real aspect:
                                                    (hasContent && sourceSize.height > 0) ? sourceSize.width / sourceSize.height : 16 / 9
                                                width: Math.min(parent.width, parent.height * aspect)
                                                height: width / aspect
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                visible: !sc.hasContent
                                                text: "\uf2d0"
                                                color: Theme.dim
                                                font { family: Theme.font; pixelSize: 24 }
                                            }
                                        }
                                    }

                                    // app icon (live preview off)
                                    Image {
                                        id: appIcon
                                        visible: !win.live && status === Image.Ready
                                        anchors.centerIn: parent
                                        width: Math.min(parent.width, parent.height) * 0.52
                                        height: width
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(160, 160)
                                        source: win.live ? "" : ovr.iconFor(cell.modelData)
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !win.live && appIcon.status !== Image.Ready
                                        text: "\uf2d0"
                                        color: Theme.dim
                                        font { family: Theme.font; pixelSize: Math.round(28 * ovr.u) }
                                    }

                                    // title: a small pill along the bottom edge (live preview only)
                                    Rectangle {
                                        visible: win.live
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                                  leftMargin: 6; rightMargin: 6; bottomMargin: 6 }
                                        height: 20
                                        radius: 10
                                        color: Qt.alpha(Theme.bg, 0.72)
                                        border.width: 1
                                        border.color: Qt.alpha(Theme.border, 0.4)
                                        Text {
                                            anchors { left: parent.left; right: parent.right
                                                      leftMargin: 10; rightMargin: 10
                                                      verticalCenter: parent.verticalCenter }
                                            text: cell.modelData.title || ""
                                            elide: Text.ElideRight
                                            color: Theme.fg
                                            font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cellArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                    property bool dragging: false
                                    property bool wasDragged: false
                                    property point pressPos

                                    onPressed: mouse => {
                                        pressPos = Qt.point(mouse.x, mouse.y)
                                        dragging = false
                                        wasDragged = false
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed && ovr.pointerMoved(cellArea, mouse.x, mouse.y)) ovr.sel = slot.index
                                        if (!pressed || mouse.buttons !== Qt.LeftButton) return
                                        if (!dragging && Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) > 14) {
                                            dragging = true
                                            wasDragged = true
                                            ovr.dragWin = cell.modelData
                                        }
                                        if (dragging) {
                                            const p = mapToItem(ovr, mouse.x, mouse.y)
                                            ovr.dragX = p.x
                                            ovr.dragY = p.y
                                            ovr.dropCard = ovr.cardAt(p.x, p.y)
                                        }
                                    }
                                    onReleased: mouse => {
                                        if (dragging) {
                                            dragging = false
                                            ovr.finishDrag()
                                        }
                                    }
                                    onClicked: mouse => {
                                        if (wasDragged) return
                                        if (mouse.button === Qt.MiddleButton) {
                                            ovr.closeWindow(cell.modelData)
                                        } else {
                                            ovr.focusWindow(cell.modelData)
                                        }
                                    }
                                }

                                // close button while hovering (after the MouseArea so it takes the click)
                                Rectangle {
                                    readonly property bool shown: (cellArea.containsMouse || closeArea.containsMouse) && !cellArea.dragging
                                    x: parent.width - width - 8
                                    y: 8
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: closeArea.containsMouse ? Qt.alpha(Theme.warn, 0.92) : Qt.alpha(Theme.bg, 0.85)
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.border, 0.7)
                                    opacity: shown ? 1 : 0
                                    scale: closeArea.pressed ? 0.85 : (shown ? 1 : 0.6)
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf00d"
                                        color: closeArea.containsMouse ? Theme.bg : Theme.muted
                                        font { family: Theme.font; pixelSize: 10 }
                                    }
                                    MouseArea {
                                        id: closeArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ovr.closeWindow(cell.modelData)
                                    }
                                }
                            }
                        }
                    }

                    // pinned apps: a small chip with their icons (right-click the card to edit them)
                    Rectangle {
                        id: pinChip
                        readonly property var cls: win.rules.classesFor(slot.entry.key)
                        anchors { right: parent.right; bottom: parent.bottom
                                  rightMargin: 16 * ovr.u; bottomMargin: 16 * ovr.u }
                        height: 26 * ovr.u
                        width: chipRow.width + 18 * ovr.u
                        radius: height / 2
                        color: Qt.alpha(Theme.bg, 0.72)
                        border.width: 1
                        border.color: Qt.alpha(Theme.border, 0.6)
                        opacity: cls.length > 0 ? 1 : 0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 5 * ovr.u
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf08d"
                                color: Theme.dim
                                font { family: Theme.font; pixelSize: Math.round(11 * ovr.u) }
                            }
                            Repeater {
                                model: Math.min(3, pinChip.cls.length)
                                delegate: Image {
                                    required property int index
                                    width: 16 * ovr.u
                                    height: width
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectFit
                                    sourceSize: Qt.size(48, 48)
                                    source: ovr.iconForClass(pinChip.cls[index])
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: pinChip.cls.length > 3
                                text: "+" + (pinChip.cls.length - 3)
                                color: Theme.muted
                                font { family: Theme.font; pixelSize: Math.round(12 * ovr.u); bold: true }
                            }
                        }
                    }

                    // workspace number: a small pill on the corner of the first window
                    // (empty workspaces show their number big, in the middle)
                    Rectangle {
                        visible: slot.wins.length > 0
                        x: 20 * ovr.u
                        y: 20 * ovr.u
                        height: 22 * ovr.u
                        width: Math.max(height, numText.implicitWidth + 16 * ovr.u)
                        radius: height / 2
                        color: Qt.alpha(Theme.bg, 0.72)
                        border.width: 1
                        border.color: Qt.alpha(Theme.border, 0.6)
                        Text {
                            id: numText
                            anchors.centerIn: parent
                            text: slot.entry.label
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: Math.round(15 * ovr.u); bold: true }
                        }
                    }
                }
            }
        }

        // ── Bottom row: live preview | monitor | key hints ───────────────────
        Item {
            id: bottom
            x: ovr.mx
            width: ovr.width - ovr.mx * 2
            height: 60 * ovr.u
            y: ovr.height - 132 * ovr.u - height / 2 + (1 - Math.min(1, ovr.intro)) * 24 * ovr.u
            opacity: Math.min(1, ovr.intro * 2)

            // live preview switch
            Row {
                id: leftRow
                spacing: 18 * ovr.u
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Live Preview"
                    color: Theme.fg
                    opacity: win.live ? 0.8 : 0.45
                    Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                    font { family: Theme.font; pixelSize: Math.round(22 * ovr.u) }
                }
                Rectangle {
                    id: sw
                    width: 64 * ovr.u
                    height: 36 * ovr.u
                    radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    // on = the accent color, off = a quiet track
                    color: win.live ? Theme.pop : Qt.alpha(Theme.fg, 0.22)
                    scale: swArea.pressed ? 0.95 : 1
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: sw.height - 8 * ovr.u
                        height: width
                        radius: width / 2
                        y: 4 * ovr.u
                        x: win.live ? sw.width - width - 4 * ovr.u : 4 * ovr.u
                        color: win.live ? Theme.bg : Theme.fg
                        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }
                    MouseArea {
                        id: swArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.liveToggled()
                    }
                }
            }

            // current monitor
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                // centered on the screen, but never wider than the free space between the
                // switch on the left and the key hints on the right
                width: Math.max(120 * ovr.u, Math.min(1040 * ovr.u,
                       2 * (Math.min(bottom.width / 2 - leftRow.width, bottom.width / 2 - hintPill.width) - 40 * ovr.u)))
                height: parent.height
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 6 * ovr.u
                    spacing: 10 * ovr.u
                    Text {
                        text: "Monitor"
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: Math.round(22 * ovr.u); weight: Font.DemiBold }
                    }
                    Text {
                        text: win.modelData.name
                        color: Theme.fg
                        opacity: 0.45
                        font { family: Theme.font; pixelSize: Math.round(22 * ovr.u) }
                    }
                }
                Divider {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2 * ovr.u
                    width: parent.width
                }
            }

            // key hints
            Rectangle {
                id: hintPill
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: hintText.implicitWidth + 36 * ovr.u
                height: 32 * ovr.u
                radius: height / 2
                color: Qt.alpha(Theme.fg, 0.06)
                border.width: 1
                border.color: Qt.alpha(Theme.border, 0.4)
                Text {
                    id: hintText
                    anchors.centerIn: parent
                    text: "arrows/hjkl move \u2022 Enter go \u2022 1-9 jump \u2022 P preview \u2022 A pin apps \u2022 Esc close"
                    color: Theme.fg
                    opacity: 0.5
                    font { family: Theme.font; pixelSize: Math.round(14 * ovr.u) }
                }
            }
        }

        // ── Pin panel: right-click a card (or A) to pin apps to that workspace ──
        // Click outside closes it. Two pages in one card: the pinned tiles, and the app picker.
        MouseArea {
            anchors.fill: parent
            z: 150
            enabled: ovr.pinOpen
            acceptedButtons: Qt.AllButtons
            onClicked: ovr.closePins()
            onWheel: wheel => wheel.accepted = true
        }

        Item {
            id: pin
            z: 200

            readonly property bool shown: ovr.pinOpen
            readonly property bool addMode: ovr.pinMode === "add"
            readonly property var classes: ovr.pinEntry ? win.rules.classesFor(ovr.pinEntry.key) : []

            readonly property real pad: 20 * ovr.u
            readonly property real ts: 60 * ovr.u               // tile size
            readonly property real sp: 10 * ovr.u
            readonly property int cols: Math.max(1, Math.floor((width - 2 * pad + sp) / (ts + sp)))
            readonly property int rows: Math.max(1, Math.ceil((classes.length + 1) / cols))
            readonly property real pinsH: pad + 34 * ovr.u + 14 * ovr.u + rows * ts + (rows - 1) * sp
                                          + 14 * ovr.u + 18 * ovr.u + pad
            readonly property real addH: 456 * ovr.u

            width: 372 * ovr.u
            height: addMode ? addH : pinsH
            Behavior on height { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

            // centered on its card, kept on screen
            x: Math.max(24 * ovr.u, Math.min(ovr.width - width - 24 * ovr.u, ovr.pinCx - width / 2))
            y: Math.max(24 * ovr.u, Math.min(ovr.height - height - 24 * ovr.u, ovr.pinCy - height / 2))

            // open: fade (animMed) + grow from the card (animSlow, OutBack); close: faster, no overshoot
            property real fade: shown ? 1 : 0
            Behavior on fade { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
            property real grow: shown ? 1 : 0
            Behavior on grow {
                NumberAnimation {
                    duration: pin.shown ? Theme.animSlow : Theme.animMed
                    easing.type: pin.shown ? Easing.OutBack : Easing.OutCubic
                    easing.overshoot: 0.8
                }
            }
            opacity: fade
            visible: fade > 0.01 || shown
            transform: Scale {
                origin.x: ovr.pinCx - pin.x
                origin.y: ovr.pinCy - pin.y
                xScale: 0.94 + 0.06 * pin.grow
                yScale: 0.94 + 0.06 * pin.grow
            }

            // swallow clicks on the panel itself (the scrim behind would close it)
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            SoftCard {
                id: pinCard
                anchors.fill: parent
                radius: (Theme.radius + 6) * ovr.u
                depth: 1.4

                // ── Page 1: the pinned apps + an add tile ───────────────────
                Item {
                    id: pinsPage
                    anchors.fill: parent
                    opacity: pin.addMode ? 0 : 1
                    visible: opacity > 0.01
                    enabled: !pin.addMode
                    Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                    Row {
                        x: pin.pad
                        y: pin.pad
                        height: 34 * ovr.u
                        spacing: 10 * ovr.u
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf08d"
                            color: Theme.dim
                            font { family: Theme.font; pixelSize: Math.round(16 * ovr.u) }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Pinned to workspace"
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: Math.round(18 * ovr.u); weight: Font.Medium }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ovr.pinEntry ? ovr.pinEntry.label : ""
                            color: Theme.pop
                            font { family: Theme.font; pixelSize: Math.round(18 * ovr.u); weight: Font.Bold }
                        }
                    }

                    Flow {
                        x: pin.pad
                        y: pin.pad + 34 * ovr.u + 14 * ovr.u
                        width: pin.width - 2 * pin.pad
                        spacing: pin.sp
                        move: Transition { NumberAnimation { properties: "x,y"; duration: Theme.animMed; easing.type: Easing.OutCubic } }

                        Repeater {
                            model: ScriptModel { values: pin.classes }

                            delegate: Item {
                                id: tile
                                required property var modelData             // window class
                                readonly property string appName: ovr.nameForClass(modelData)
                                width: pin.ts
                                height: pin.ts

                                // tiny pop when it appears
                                property real born: 0
                                Component.onCompleted: born = 1
                                Behavior on born { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }
                                scale: 0.6 + 0.4 * born
                                opacity: Math.min(1, born * 2)

                                function unpin() {
                                    ovr.pinHover = ""
                                    win.rules.remove(ovr.pinEntry.key, modelData)
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14 * ovr.u
                                    color: Qt.alpha(Theme.fg, tileArea.containsMouse ? 0.09 : 0.04)
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.border, tileArea.containsMouse ? 0.9 : 0.45)
                                    scale: tileArea.pressed ? 0.95 : 1
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

                                    Image {
                                        id: tileIcon
                                        anchors.centerIn: parent
                                        width: 34 * ovr.u
                                        height: width
                                        visible: status === Image.Ready
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(96, 96)
                                        source: ovr.iconForClass(tile.modelData)
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: tileIcon.status !== Image.Ready
                                        text: "\uf2d0"
                                        color: Theme.dim
                                        font { family: Theme.font; pixelSize: Math.round(24 * ovr.u) }
                                    }
                                }

                                MouseArea {
                                    id: tileArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: {
                                        if (containsMouse) ovr.pinHover = tile.appName
                                        else if (ovr.pinHover === tile.appName) ovr.pinHover = ""
                                    }
                                    onClicked: mouse => { if (mouse.button === Qt.RightButton) tile.unpin() }
                                }

                                // unpin badge while hovering (after the MouseArea so it takes the click)
                                Rectangle {
                                    readonly property bool shown: tileArea.containsMouse || rmArea.containsMouse
                                    x: parent.width - width * 0.7
                                    y: -height * 0.3
                                    width: 20 * ovr.u
                                    height: width
                                    radius: width / 2
                                    color: rmArea.containsMouse ? Qt.alpha(Theme.warn, 0.92) : Qt.alpha(Theme.bg, 0.9)
                                    border.width: 1
                                    border.color: Qt.alpha(Theme.border, 0.7)
                                    opacity: shown ? 1 : 0
                                    scale: rmArea.pressed ? 0.85 : (shown ? 1 : 0.6)
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\uf00d"
                                        color: rmArea.containsMouse ? Theme.bg : Theme.muted
                                        font { family: Theme.font; pixelSize: Math.round(9 * ovr.u) }
                                    }
                                    MouseArea {
                                        id: rmArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: tile.unpin()
                                    }
                                }
                            }
                        }

                        // the add tile
                        Item {
                            width: pin.ts
                            height: pin.ts
                            Rectangle {
                                anchors.fill: parent
                                radius: 14 * ovr.u
                                color: Qt.alpha(Theme.fg, addArea.containsMouse ? 0.08 : 0.02)
                                border.width: 1
                                border.color: Qt.alpha(Theme.border, addArea.containsMouse ? 0.9 : 0.35)
                                scale: addArea.pressed ? 0.95 : 1
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                                Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }
                                Text {
                                    anchors.centerIn: parent
                                    text: "\uf067"
                                    color: addArea.containsMouse ? Theme.fg : Theme.dim
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    font { family: Theme.font; pixelSize: Math.round(20 * ovr.u) }
                                }
                            }
                            MouseArea {
                                id: addArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onContainsMouseChanged: {
                                    if (containsMouse) ovr.pinHover = "Add an app"
                                    else if (ovr.pinHover === "Add an app") ovr.pinHover = ""
                                }
                                onClicked: ovr.pinMode = "add"
                            }
                        }
                    }

                    // caption: the hovered app, or a hint
                    Text {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                  leftMargin: pin.pad; rightMargin: pin.pad; bottomMargin: pin.pad }
                        elide: Text.ElideRight
                        text: ovr.pinHover !== "" ? ovr.pinHover
                              : (pin.classes.length === 0 ? "New windows of pinned apps open here"
                                                          : "Right-click or \u00d7 to unpin")
                        color: Theme.fg
                        opacity: 0.5
                        font { family: Theme.font; pixelSize: Math.round(13 * ovr.u) }
                    }
                }

                // ── Page 2: the app picker ──────────────────────────────────
                Item {
                    id: addPage
                    anchors.fill: parent
                    clip: true
                    opacity: pin.addMode ? 1 : 0
                    visible: pin.addMode || opacity > 0.01
                    enabled: pin.addMode
                    Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                    Connections {
                        target: ovr
                        function onPinModeChanged() {
                            if (ovr.pinMode === "add") {
                                search.text = ""
                                Qt.callLater(() => search.forceActiveFocus())
                            }
                        }
                    }

                    // header: back | Add app | workspace
                    Item {
                        id: addHead
                        x: pin.pad
                        y: pin.pad
                        width: pin.width - 2 * pin.pad
                        height: 34 * ovr.u

                        Rectangle {
                            id: backBtn
                            width: 30 * ovr.u
                            height: width
                            radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: Qt.alpha(Theme.fg, backArea.containsMouse ? 0.10 : 0.04)
                            border.width: 1
                            border.color: Qt.alpha(Theme.border, backArea.containsMouse ? 0.9 : 0.4)
                            scale: backArea.pressed ? 0.9 : 1
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                            Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                text: "\uf053"
                                color: backArea.containsMouse ? Theme.fg : Theme.dim
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                font { family: Theme.font; pixelSize: Math.round(11 * ovr.u) }
                            }
                            MouseArea {
                                id: backArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { ovr.pinMode = "pins"; ovr.forceActiveFocus() }
                            }
                        }
                        Text {
                            x: backBtn.width + 12 * ovr.u
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Add app"
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: Math.round(18 * ovr.u); weight: Font.Medium }
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Workspace " + (ovr.pinEntry ? ovr.pinEntry.label : "")
                            color: Theme.dim
                            font { family: Theme.font; pixelSize: Math.round(14 * ovr.u) }
                        }
                    }

                    // search field
                    Rectangle {
                        id: searchBox
                        x: pin.pad
                        y: pin.pad + 34 * ovr.u + 12 * ovr.u
                        width: pin.width - 2 * pin.pad
                        height: 38 * ovr.u
                        radius: height / 2
                        color: Theme.trough
                        border.width: 1
                        border.color: Qt.alpha(search.activeFocus ? Theme.pop : Theme.border, search.activeFocus ? 0.8 : 0.4)
                        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                        Text {
                            id: searchGlyph
                            x: 16 * ovr.u
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf002"
                            color: Theme.dim
                            font { family: Theme.font; pixelSize: Math.round(14 * ovr.u) }
                        }
                        TextInput {
                            id: search
                            anchors { left: searchGlyph.right; right: parent.right
                                      leftMargin: 10 * ovr.u; rightMargin: 16 * ovr.u
                                      verticalCenter: parent.verticalCenter }
                            clip: true
                            color: Theme.fg
                            selectionColor: Theme.pop
                            selectedTextColor: Theme.bg
                            font { family: Theme.font; pixelSize: Math.round(15 * ovr.u) }
                            onTextChanged: { ovr.pinQuery = text; list.currentIndex = 0 }

                            Keys.onEscapePressed: { ovr.pinMode = "pins"; ovr.forceActiveFocus() }
                            Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                            Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1)
                            Keys.onReturnPressed: pickCurrent()
                            Keys.onEnterPressed: pickCurrent()
                            function pickCurrent() {
                                const it = list.currentItem
                                if (it) ovr.pinPick(it.modelData)
                            }

                            Text {
                                visible: search.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search apps"
                                color: Theme.dim
                                font: search.font
                            }
                        }
                    }

                    // results: one highlight glides between the rows
                    ListView {
                        id: list
                        x: pin.pad
                        y: searchBox.y + searchBox.height + 10 * ovr.u
                        width: pin.width - 2 * pin.pad
                        height: pin.addH - y - pin.pad
                        clip: true
                        spacing: 2 * ovr.u
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: 0
                        highlightMoveDuration: 150
                        highlightMoveVelocity: -1

                        model: ScriptModel {
                            values: (pin.addMode && ovr.pinOpen) ? ovr.pickerItems(ovr.pinQuery) : []
                            objectProp: "cls"
                        }
                        highlight: Rectangle {
                            radius: 12 * ovr.u
                            color: Qt.alpha(Theme.fg, 0.09)
                        }

                        delegate: Item {
                            id: row
                            required property var modelData     // { cls, name, icon, open }
                            required property int index
                            readonly property bool here:
                                pin.classes.some(c => c.toLowerCase() === modelData.cls.toLowerCase())
                            readonly property string elsewhere: {
                                const k = win.rules.workspaceOf(modelData.cls)
                                return (k !== "" && !here) ? k.replace("special:", "") : ""
                            }
                            width: list.width
                            height: 46 * ovr.u

                            Image {
                                id: rowIcon
                                x: 12 * ovr.u
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28 * ovr.u
                                height: width
                                visible: status === Image.Ready
                                asynchronous: true
                                fillMode: Image.PreserveAspectFit
                                sourceSize: Qt.size(84, 84)
                                source: row.modelData.icon
                            }
                            Text {
                                x: 12 * ovr.u
                                width: rowIcon.width
                                anchors.verticalCenter: parent.verticalCenter
                                visible: rowIcon.status !== Image.Ready
                                horizontalAlignment: Text.AlignHCenter
                                text: "\uf2d0"
                                color: Theme.dim
                                font { family: Theme.font; pixelSize: Math.round(20 * ovr.u) }
                            }
                            Text {
                                anchors { left: rowIcon.right; right: stateText.left
                                          leftMargin: 12 * ovr.u; rightMargin: 8 * ovr.u
                                          verticalCenter: parent.verticalCenter }
                                text: row.modelData.name
                                elide: Text.ElideRight
                                color: list.currentIndex === row.index ? Theme.fg : Theme.muted
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                font { family: Theme.font; pixelSize: Math.round(15 * ovr.u) }
                            }
                            Text {
                                id: stateText
                                anchors { right: parent.right; rightMargin: 14 * ovr.u; verticalCenter: parent.verticalCenter }
                                text: row.here ? "\uf00c"
                                      : row.elsewhere !== "" ? "on " + row.elsewhere
                                      : row.modelData.custom ? "class"
                                      : row.modelData.open ? "open" : ""
                                color: row.here ? Theme.fg : Theme.dim
                                font { family: Theme.font; pixelSize: Math.round(row.here ? 14 : 12) * ovr.u }
                            }

                            MouseArea {
                                id: rowArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: mouse => {
                                    if (ovr.pointerMoved(rowArea, mouse.x, mouse.y)) list.currentIndex = row.index
                                }
                                onClicked: ovr.pinPick(row.modelData)
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: list.count === 0
                            text: "No apps found"
                            color: Theme.dim
                            font { family: Theme.font; pixelSize: Math.round(14 * ovr.u) }
                        }
                    }
                }
            }
        }


        // The window being carried follows the cursor
        SoftCard {
            visible: ovr.dragWin !== null
            z: 100
            width: 190
            height: 190 / ovr.aspect
            x: ovr.dragX - width / 2
            y: ovr.dragY - height / 2
            radius: 12
            depth: 1.5
            edgeColor: Qt.alpha(Theme.pop, 0.9)

            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                text: ovr.dragWin?.title ?? ""
                elide: Text.ElideRight
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
        }
    }
}
