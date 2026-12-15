import Quickshell
import QtQuick

// Power button with a tray.
//   Lock / Suspend           run right away
//   Logout / Reboot / Shutdown  arm on the first click, run on the second (disarms after 3 s),
//                            so a stray click can't take the session down
// Keyboard: Up/Down (or J/K) + Enter, or the letter shown at the right of each row. Esc closes.
// The panel itself is the shared SlidePopup (same look and motion as the clock and media panels).
Item {
    id: root
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    property alias open: popup.open     // the panel's open state

    // Highlighted row (hover or keyboard) and the row waiting for its confirming second click.
    property int current: -1
    property int armed: -1

    // Auto-hide: while the menu is open the mouse is on the full-screen overlay, not on the
    // bar, so tell the auto-hide logic to keep the bar on screen (same as NotificationBell.qml).
    onOpenChanged: {
        BarVisibility.holdCount += open ? 1 : -1
        armed = -1
        if (open) {
            current = -1
        } else {
            disarmTimer.stop()
        }
    }
    Component.onDestruction: if (open) BarVisibility.holdCount -= 1

    // Same command as SUPER+M in hyprland.lua: closes everything gracefully through
    // hyprshutdown when it is installed, otherwise exits Hyprland.
    readonly property string logoutCommand:
        "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"

    // key:     shortcut letter (also shown in the row)
    // confirm: needs a second click / key press
    // danger:  glyph always tinted red
    // sep:     draw a divider above the row
    readonly property var actions: [
        { key: "L", glyph: "\uf023", label: "Lock",     confirm: false, danger: false, sep: false,
          cmd: ["sh", "-c", "pidof hyprlock || exec hyprlock"] },
        { key: "S", glyph: "\uf186", label: "Suspend",  confirm: false, danger: false, sep: false,
          cmd: ["systemctl", "suspend"] },
        { key: "O", glyph: "\uf2f5", label: "Logout",   confirm: true,  danger: false, sep: true,
          cmd: ["sh", "-c", root.logoutCommand] },
        { key: "R", glyph: "\uf021", label: "Reboot",   confirm: true,  danger: false, sep: false,
          cmd: ["systemctl", "reboot"] },
        { key: "P", glyph: "\uf011", label: "Shutdown", confirm: true,  danger: true,  sep: false,
          cmd: ["systemctl", "poweroff"] }
    ]

    function trigger(i) {
        const a = actions[i]
        if (a.confirm && armed !== i) {
            armed = i
            disarmTimer.restart()
            return
        }
        open = false
        Quickshell.execDetached(a.cmd)
    }

    Timer {
        id: disarmTimer
        interval: 3000
        onTriggered: root.armed = -1
    }

    Text {
        id: icon
        text: "\uf011"
        // gray normally, white while the menu is open, red only on mouse over
        color: iconArea.containsMouse ? Theme.warn
             : root.open ? Theme.accent
             : Theme.dim
        font { family: Theme.font; pixelSize: Theme.fontSize + 2}
        scale: iconArea.pressed ? 0.85 : 1
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: iconArea
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open = !root.open
    }

    component Entry: Rectangle {
        id: entry
        property int idx
        property var spec

        readonly property bool selected: root.current === idx
        readonly property bool armed: root.armed === idx
        readonly property color tint: (armed || spec.danger) ? Theme.warn
                                    : selected ? Theme.fg : Theme.muted

        width: parent.width
        height: 32
        radius: 10
        color: armed ? Qt.alpha(Theme.warn, 0.18) : Qt.alpha(Theme.fg, selected ? 0.09 : 0)
        scale: entryArea.pressed ? 0.97 : 1
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 10
            spacing: 12

            Text {
                width: 18
                text: entry.spec.glyph
                color: entry.tint
                horizontalAlignment: Text.AlignHCenter
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Text {
                // "Reboot" -> "Reboot?" while waiting for the confirming click
                text: entry.armed ? entry.spec.label + "?" : entry.spec.label
                color: entry.armed ? Theme.warn : Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
        }

        // shortcut hint
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: entry.spec.key
            color: Theme.dim
            font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
        }

        MouseArea {
            id: entryArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.current = entry.idx
            onClicked: root.trigger(entry.idx)
        }
    }

    // The panel: shared SlidePopup (soft card, fade + grow out of the button, click outside / Esc closes)
    SlidePopup {
        id: popup
        anchorItem: root
        barWindow: root.QsWindow.window
        contentWidth: 178
        contentHeight: menu.implicitHeight + 2 * padding
        padding: 8

        // everything except Esc (handled by SlidePopup) comes here
        onKeyPressed: event => {
            const n = root.actions.length
            if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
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

        Column {
            id: menu
            anchors.fill: parent
            spacing: 2

            Repeater {
                model: root.actions
                delegate: Column {
                    required property int index
                    required property var modelData
                    width: menu.width

                    // divider above the session-ending group
                    Item {
                        visible: modelData.sep
                        width: parent.width
                        height: visible ? 9 : 0
                        Divider {
                            anchors.centerIn: parent
                            width: parent.width - 12
                        }
                    }
                    Entry { idx: index; spec: modelData }
                }
            }
        }
    }
}
