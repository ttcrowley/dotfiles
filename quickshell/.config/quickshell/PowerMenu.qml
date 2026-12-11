import Quickshell
import Quickshell.Wayland
import QtQuick

// Power button with a tray.
//   Lock / Suspend           run right away
//   Logout / Reboot / Shutdown  arm on the first click, run on the second (disarms after 3 s),
//                            so a stray click can't take the session down
// Keyboard: Up/Down (or J/K) + Enter, or the letter shown at the right of each row. Esc closes.
Item {
    id: root
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    property bool open: false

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
            Qt.callLater(() => keys.forceActiveFocus())
        } else {
            disarmTimer.stop()
        }
    }
    Component.onDestruction: if (open) BarVisibility.holdCount -= 1

    readonly property bool vertical: BarState.vertical

    // Horizontal bar: menu hangs under the bar, right-aligned.
    readonly property int menuTop: (root.QsWindow.window?.height ?? 0) + 10
    readonly property int menuRight: 12
    // Vertical bar: menu sits to the right of the bar, bottom-aligned
    // (+6 = the bar's own left margin, +10 = gap)
    readonly property int menuLeft: (root.QsWindow.window?.width ?? 0) + 6 + 10
    readonly property int menuBottom: 6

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
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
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
        readonly property color tint: (armed || spec.danger) ? Theme.warn : Theme.fg

        width: parent.width
        height: 32
        radius: Theme.radiusSmall
        color: armed ? Qt.alpha(Theme.warn, 0.18)
             : selected ? Theme.border
             : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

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
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.current = entry.idx
            onClicked: root.trigger(entry.idx)
        }
    }

    // Transparent full-screen layer: any click outside the menu closes it
    PanelWindow {
        id: overlay
        visible: root.open
        screen: root.QsWindow.window?.screen ?? null
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        // Exclusive while open so the keyboard shortcuts work without clicking first
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Item {
            id: keys
            focus: true
            Keys.onPressed: (event) => {
                const n = root.actions.length
                if (event.key === Qt.Key_Escape) {
                    root.open = false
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
                event.accepted = true
            }
        }

        Rectangle {
            id: menuBox
            x: root.vertical ? root.menuLeft : parent.width - width - root.menuRight
            y: root.vertical ? parent.height - height - root.menuBottom : root.menuTop
            width: 170
            height: menu.implicitHeight + 16
            radius: Theme.radius
            color: Theme.surface
            border { color: Theme.border; width: 1 }

            // Swallows clicks on the gaps between entries
            MouseArea { anchors.fill: parent }

            Column {
                id: menu
                anchors.fill: parent
                anchors.margins: 8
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
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                height: 1
                                color: Theme.border
                            }
                        }
                        Entry { idx: index; spec: modelData }
                    }
                }
            }
        }
    }
}
