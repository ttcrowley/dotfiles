import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

// The overview on one screen (see Overview.qml for what it does).
PanelWindow {
    id: win

    required property var modelData
    property bool open: false
    signal closeRequested()

    screen: modelData

    readonly property bool onFocusedScreen:
        Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name === modelData.name : true

    // stays mapped until the fade-in state is gone (closing is instant, see content.opacity)
    visible: onFocusedScreen && (open || content.opacity > 0.01)
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qs-overview"
    WlrLayershell.keyboardFocus: (open && onFocusedScreen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: content
        anchors.fill: parent
        focus: true

        // fades in; closing is instant, which also tears down every live capture at once
        opacity: win.open ? 1 : 0
        Behavior on opacity {
            enabled: win.open
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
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
        function buildEntries() {
            const mon = Hyprland.focusedMonitor?.name
            const ids = [1, 2, 3, 4]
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

        // ── Card grid sizing ────────────────────────────────────────────────
        readonly property real aspect: (width > 0 && height > 0) ? width / height : 16 / 9
        readonly property int gap: 18
        readonly property int n: entries.length
        readonly property int cols: n <= 3 ? Math.max(1, n) : n === 4 ? 2 : n <= 6 ? 3 : n === 9 ? 3 : 4
        readonly property int rows: Math.max(1, Math.ceil(n / cols))
        readonly property real availW: width * 0.88
        readonly property real availH: height * 0.80
        readonly property real cardW: Math.max(120, Math.min(
            (availW - (cols - 1) * gap) / cols,
            (availH - (rows - 1) * gap) / rows * aspect))
        readonly property real cardH: cardW / aspect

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
                if (content.pendingExpr !== "") content.dispatchLua(content.pendingExpr)
                content.pendingExpr = ""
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
                const p = c.mapFromItem(content, px, py)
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
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Tab) {
                win.closeRequested()
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                const id = event.key - Qt.Key_0
                content.gotoEntry({ key: id, target: String(id) })
            }
            event.accepted = true
        }

        // ── Backdrop: click outside the cards closes ────────────────────────
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.bg, 0.82)
        }
        MouseArea {
            anchors.fill: parent
            onClicked: win.closeRequested()
        }

        // ── Workspace cards ─────────────────────────────────────────────────
        Grid {
            anchors.centerIn: parent
            columns: content.cols
            spacing: content.gap

            Repeater {
                id: cards
                model: content.entries

                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property var entry: modelData
                    readonly property var wins: win.open ? content.windowsFor(entry.key) : []
                    readonly property bool isActive: !!Hyprland.focusedWorkspace
                        && (typeof entry.key === "number"
                            ? Hyprland.focusedWorkspace.id === entry.key
                            : Hyprland.focusedWorkspace.name === entry.key)
                    readonly property bool isDrop: content.dropCard === card

                    width: content.cardW
                    height: content.cardH

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: Qt.alpha(Theme.surface, 0.92)
                        border.width: 2
                        border.color: card.isDrop ? Theme.fg : card.isActive ? Theme.pop : Theme.border
                        Behavior on border.color { ColorAnimation { duration: 120 } }
                    }

                    // click on the card itself (not on a window): go to that workspace
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            content.gotoEntry(card.entry)
                        }
                    }

                    // workspace label
                    Rectangle {
                        x: 10
                        y: 10
                        height: 22
                        width: labelText.implicitWidth + 18
                        radius: 11
                        color: card.isActive ? Theme.pop : Theme.border
                        Text {
                            id: labelText
                            anchors.centerIn: parent
                            text: card.entry.label
                            color: card.isActive ? Theme.bg : Theme.fg
                            font { family: Theme.font; pixelSize: Theme.fontSize - 1; bold: true }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: card.wins.length === 0
                        text: "Empty"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }

                    // window thumbnails
                    Grid {
                        id: thumbs
                        x: 10
                        y: 40
                        spacing: 8

                        readonly property int tc: card.wins.length <= 1 ? 1 : card.wins.length <= 4 ? 2 : 3
                        readonly property int tr: Math.max(1, Math.ceil(card.wins.length / tc))
                        readonly property real cw: (card.width - 20 - (tc - 1) * 8) / tc
                        readonly property real ch: (card.height - 50 - (tr - 1) * 8) / tr
                        columns: tc

                        Repeater {
                            model: card.wins

                            delegate: Item {
                                id: cell
                                required property var modelData     // a HyprlandToplevel
                                readonly property bool isDragged: content.dragWin === modelData

                                width: thumbs.cw
                                height: thumbs.ch
                                opacity: isDragged ? 0.35 : 1

                                Rectangle {
                                    id: frame
                                    anchors.fill: parent
                                    radius: 8
                                    color: Qt.alpha(Theme.bg, 0.6)
                                    border.width: 1
                                    border.color: cellArea.containsMouse ? Theme.muted
                                                : cell.modelData.activated ? Theme.fg
                                                : Theme.border
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    ClippingRectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 7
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
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !sc.hasContent
                                        text: "\uf2d0"
                                        color: Theme.dim
                                        font { family: Theme.font; pixelSize: 24 }
                                    }

                                    // title strip
                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                                  leftMargin: 1; rightMargin: 1; bottomMargin: 1 }
                                        height: 20
                                        radius: 6
                                        color: Qt.alpha(Theme.bg, 0.75)
                                        Text {
                                            anchors { left: parent.left; right: parent.right
                                                      leftMargin: 8; rightMargin: 8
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
                                        if (!pressed || mouse.buttons !== Qt.LeftButton) return
                                        if (!dragging && Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) > 14) {
                                            dragging = true
                                            wasDragged = true
                                            content.dragWin = cell.modelData
                                        }
                                        if (dragging) {
                                            const p = mapToItem(content, mouse.x, mouse.y)
                                            content.dragX = p.x
                                            content.dragY = p.y
                                            content.dropCard = content.cardAt(p.x, p.y)
                                        }
                                    }
                                    onReleased: mouse => {
                                        if (dragging) {
                                            dragging = false
                                            content.finishDrag()
                                        }
                                    }
                                    onClicked: mouse => {
                                        if (wasDragged) return
                                        if (mouse.button === Qt.MiddleButton) {
                                            content.closeWindow(cell.modelData)
                                        } else {
                                            content.focusWindow(cell.modelData)
                                        }
                                    }
                                }

                                // close button while hovering (after the MouseArea so it takes the click)
                                Rectangle {
                                    x: parent.width - width - 6
                                    y: 6
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: closeArea.containsMouse ? Theme.warn : Theme.bg
                                    border.width: 1
                                    border.color: Theme.border
                                    opacity: (cellArea.containsMouse || closeArea.containsMouse) && !cellArea.dragging ? 1 : 0
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    Behavior on color { ColorAnimation { duration: 120 } }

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
                                        onClicked: content.closeWindow(cell.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // The window being carried follows the cursor
        Rectangle {
            visible: content.dragWin !== null
            z: 100
            width: 190
            height: 190 / content.aspect
            x: content.dragX - width / 2
            y: content.dragY - height / 2
            radius: 8
            color: Qt.alpha(Theme.surface, 0.95)
            border.width: 2
            border.color: Theme.pop

            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                text: content.dragWin?.title ?? ""
                elide: Text.ElideRight
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
        }
    }
}
