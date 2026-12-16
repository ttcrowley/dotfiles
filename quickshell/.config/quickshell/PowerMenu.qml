import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// Floating power bar on the right edge of the screen (one per monitor).
//   - Hidden until the mouse touches the right edge; slides in, slides out after a short grace.
//   - Lock / Suspend run right away. Logout / Reboot / Shutdown arm on the first click and run
//     on the second (disarms after 3 s), so a stray click can't take the session down.
//   - The bell at the bottom is the notification entry point: click = history panel,
//     right click = Do Not Disturb, badge = unread count.
//   - Keyboard: `qs ipc call powermenu toggle` pins the bar open and grabs the keyboard.
//     Up/Down (or J/K) + Enter, or the letter shown in each label. Esc closes.
//
// Instantiate ONCE from shell.qml:  PowerMenu {}
// (it is not part of Bar.qml anymore, and NotificationBell {} leaves the bar too)
Scope {
    id: root

    // ── Layout ──────────────────────────────────────────────
    readonly property int cardWidth: 132
    readonly property int itemH: 88
    readonly property int gap: 4
    readonly property int footerH: 68
    readonly property int edgeGap: 10       // card to screen edge
    readonly property int shadowPad: 28     // transparent room for the SoftCard shadow

    // ── State (shared by every monitor's window) ────────────
    property bool pinned: false             // opened from the keyboard / IPC
    property int current: -1                // highlighted row (hover or keyboard)
    property int armed: -1                  // row waiting for its confirming second click

    // Light mode: a lighter tile than the card (as in the mockup). Dark mode: a whisper of fg.
    readonly property color tileColor: Theme.dark ? Qt.alpha(Theme.fg, 0.07) : Qt.alpha(Theme.bg, 0.75)
    readonly property color footerColor: Qt.darker(Theme.surface, Theme.dark ? 1.25 : 1.06)

    // Same command as SUPER+M in hyprland.lua: closes everything gracefully through
    // hyprshutdown when it is installed, otherwise exits Hyprland.
    readonly property string logoutCommand:
        "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"

    // key:     shortcut letter (also shown in the label)
    // confirm: needs a second click / key press
    // danger:  idle icon in Theme.red
    readonly property var actions: [
        { key: "L", icon: "lock",   label: "Lock",     confirm: false, danger: false,
          cmd: ["sh", "-c", "pidof hyprlock || exec hyprlock"] },
        { key: "S", icon: "moon",   label: "Suspend",  confirm: false, danger: false,
          cmd: ["systemctl", "suspend"] },
        { key: "O", icon: "logout", label: "Logout",   confirm: true,  danger: false,
          cmd: ["sh", "-c", root.logoutCommand] },
        { key: "R", icon: "reboot", label: "Reboot",   confirm: true,  danger: false,
          cmd: ["systemctl", "reboot"] },
        { key: "P", icon: "power",  label: "Shutdown", confirm: true,  danger: true,
          cmd: ["systemctl", "poweroff"] }
    ]

    function trigger(i) {
        const a = actions[i]
        if (a.confirm && armed !== i) {
            armed = i
            disarmTimer.restart()
            return
        }
        pinned = false
        armed = -1
        Quickshell.execDetached(a.cmd)
    }

    function reset() {
        armed = -1
        current = -1
        disarmTimer.stop()
    }

    Timer {
        id: disarmTimer
        interval: 3000
        onTriggered: root.armed = -1
    }

    // qs ipc call powermenu toggle
    IpcHandler {
        target: "powermenu"
        function toggle(): void {
            root.pinned = !root.pinned
            if (!root.pinned) root.reset()
        }
    }

    // ── One row: icon + "Label (K)" ─────────────────────────
    component Entry: Item {
        id: entry
        required property int idx
        required property var spec

        readonly property bool selected: root.current === idx
        readonly property bool armed: root.armed === idx

        width: parent.width
        height: root.itemH

        Column {
            anchors.centerIn: parent
            spacing: 8
            scale: area.pressed ? 0.93 : 1
            Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

            LineIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 34
                name: entry.spec.icon
                scale: entry.selected ? 1.16 : 1
                Behavior on scale {
                    NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                }
                // idle gray, red for shutdown, pop on hover / keyboard, warn while armed
                color: entry.armed ? Theme.warn
                     : entry.selected ? Theme.pop
                     : entry.spec.danger ? Theme.red
                     : Theme.dim
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                // "Reboot (R)" -> "Reboot?" while waiting for the confirming click
                text: entry.armed ? entry.spec.label + "?" : entry.spec.label + " (" + entry.spec.key + ")"
                color: entry.armed ? Theme.warn : entry.selected ? Theme.fg : Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.current = entry.idx
            onExited: if (root.current === entry.idx) root.current = -1
            onClicked: root.trigger(entry.idx)
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            // the keyboard pin only lands on the monitor that has focus
            readonly property bool pinnedHere:
                root.pinned && Hyprland.focusedMonitor?.name === modelData.name
            // stay out while the notification history is open
            readonly property bool hold: pinnedHere || NotifState.historyOpen
            readonly property bool wanted: triggerHover.hovered || cardHover.hovered || hold

            property bool revealed: false
            property real slide: revealed ? 0 : 1      // 0 shown .. 1 off-screen
            Behavior on slide { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

            property bool sawHover: false
            onPinnedHereChanged: if (!pinnedHere) sawHover = false
            Connections {
                target: cardHover
                function onHoveredChanged() {
                    if (cardHover.hovered) win.sawHover = true
                    else if (win.pinnedHere && win.sawHover) root.pinned = false
                }
            }

            onWantedChanged: {
                if (wanted) { hideTimer.stop(); revealed = true }
                else hideTimer.restart()
            }
            Timer {
                id: hideTimer
                interval: 350       // grace so brushing past the edge doesn't flicker
                onTriggered: { win.revealed = false; root.reset() }
            }

            // Full-height transparent strip on the right; only the card and the edge trigger
            // take input (mask), everything else is click-through. Not an exclusive zone.
            anchors { top: true; bottom: true; right: true }
            implicitWidth: root.cardWidth + root.edgeGap + root.shadowPad
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-powermenu"
            // Hidden bar = no keyboard at all (OnDemand would keep the last click's focus)
            WlrLayershell.keyboardFocus: pinnedHere ? WlrKeyboardFocus.Exclusive
                                       : revealed ? WlrKeyboardFocus.OnDemand
                                       : WlrKeyboardFocus.None

            mask: Region {
                item: card
                Region { item: trigger }
            }

            // Keyboard (works while pinned, or after clicking the card)
            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    if (!win.revealed || win.slide > 0.5) return   // not active: ignore, don't accept
                    event.accepted = true
                    const n = root.actions.length
                    if (event.key === Qt.Key_Escape) {
                        root.pinned = false
                        root.reset()
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                        root.current = (root.current + 1) % n
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                        root.current = root.current <= 0 ? n - 1 : root.current - 1
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                               || event.key === Qt.Key_Space) {
                        if (root.current >= 0) root.trigger(root.current)
                    } else if (event.text !== "") {
                        const i = root.actions.findIndex(a => a.key.toLowerCase() === event.text.toLowerCase())
                        if (i >= 0) {
                            root.current = i
                            root.trigger(i)
                        }
                    }
                }
            }

            // Thin hover strip on the screen edge, only as tall as the card
            Item {
                id: trigger
                x: parent.width - width
                width: 4
                y: card.y - 24
                height: card.height + 48
                HoverHandler { id: triggerHover }
            }

            SoftCard {
                id: card
                width: root.cardWidth
                height: 12 + menu.height + 8 + root.footerH
                x: root.shadowPad + win.slide * (root.cardWidth + root.edgeGap + root.shadowPad)
                y: (parent.height - height) / 2
                radius: Theme.radius + 6
                depth: 1.4
                opacity: 1 - win.slide

                HoverHandler { id: cardHover }

                // ── Actions ──
                Item {
                    id: menu
                    x: 12
                    y: 12
                    width: parent.width - 24
                    height: root.actions.length * root.itemH + (root.actions.length - 1) * root.gap

                    // The one highlight that glides between rows instead of recoloring each
                    property int hl: 0
                    Connections {
                        target: root
                        function onCurrentChanged() { if (root.current >= 0) menu.hl = root.current }
                    }
                    Rectangle {
                        width: parent.width
                        height: root.itemH
                        radius: 14
                        y: menu.hl * (root.itemH + root.gap)
                        opacity: root.current >= 0 ? 1 : 0
                        color: (root.armed >= 0 && root.armed === root.current)
                               ? Qt.alpha(Theme.warn, 0.18) : root.tileColor
                        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }

                    Column {
                        width: parent.width
                        spacing: root.gap
                        Repeater {
                            model: root.actions
                            delegate: Entry {
                                required property int index
                                required property var modelData
                                idx: index
                                spec: modelData
                            }
                        }
                    }
                }

                // ── Notifications footer ──
                Item {
                    id: footer
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: root.footerH

                    // darker band; the lower corners follow the card's radius
                    Rectangle {
                        anchors { fill: parent; leftMargin: 1; rightMargin: 1; bottomMargin: 1 }
                        radius: card.radius - 1
                        color: root.footerColor
                    }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top
                                  leftMargin: 1; rightMargin: 1 }
                        height: card.radius
                        color: root.footerColor
                    }
                    Divider {
                        x: 10
                        width: parent.width - 20
                    }

                    Rectangle {
                        id: bellTile
                        anchors.centerIn: parent
                        width: 52
                        height: 52
                        radius: 16
                        color: NotifState.historyOpen ? Theme.fg : "transparent"
                        scale: bellArea.pressed ? 0.93 : 1
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

                        LineIcon {
                            anchors.centerIn: parent
                            size: 28
                            name: NotifState.dnd ? "bellOff" : "bell"
                            scale: bellArea.containsMouse && !NotifState.historyOpen ? 1.16 : 1
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                            }
                            color: NotifState.historyOpen ? Theme.bg
                                 : bellArea.containsMouse ? Theme.pop
                                 : Theme.dim
                        }

                        // unread badge, pops in
                        Rectangle {
                            readonly property bool on: NotifState.unread > 0 && !NotifState.dnd
                            x: parent.width - width + 2
                            y: -2
                            width: Math.max(18, badgeText.implicitWidth + 10)
                            height: 18
                            radius: 9
                            color: Theme.pop
                            scale: on ? 1 : 0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                            }
                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: NotifState.unread > 9 ? "9+" : NotifState.unread
                                color: Theme.bg
                                font { family: Theme.font; pixelSize: Theme.fontSize - 4; bold: true }
                            }
                        }

                        MouseArea {
                            id: bellArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    NotifState.manualDnd = !NotifState.manualDnd
                                else
                                    NotifState.toggleHistory()
                            }
                        }
                    }
                }
            }
        }
    }
}
