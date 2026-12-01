import Quickshell
import Quickshell.Hyprland
import QtQuick

// Pomodoro button on the bar (tomato icon, plus the time while a session is active).
// Click: the panel slides out of the bar next to the icon; click again or outside: slides back.
//
// The popup WINDOW has a fixed size and is never resized. Only the card inside it moves
// (clipped by the window), which is what avoids the Wayland resize flicker of the old one.
Item {
    id: root
    implicitWidth: row.implicitWidth
    implicitHeight: BarState.vertical ? row.implicitHeight : 24

    readonly property bool active: PomodoroService.mode !== "idle"
    readonly property bool focused: PomodoroService.running
    readonly property string icon: BarState.vertical ? "\ue002" : "| \ue002"
    readonly property color color: (focused || popupOpen) ? Theme.pop : Theme.dim

    // ── Popup geometry / animation ──────────────────────────
    readonly property int panelW: panel.implicitWidth
    readonly property int gap: 8

    property bool popupOpen: false
    property real slideT: popupOpen ? 1 : 0       // 0 = tucked into the bar, 1 = fully out
    Behavior on slideT {
        NumberAnimation {
            duration: root.popupOpen ? 380 : 280
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]   // snappy ease-in-out
        }
    }

    // Where the popup sits, in bar-window coordinates (computed right before opening).
    // The collapsed card is centered on the bar; opening the submenu grows it downward.
    function place(): void {
        const w = root.QsWindow.window
        if (BarState.vertical)   // right of the bar, vertically centered on it
            popup.anchor.rect = Qt.rect(w.width + gap, (w.height - panel.collapsedH) / 2, 1, 1)
        else                     // under the bar, horizontally centered on it
            popup.anchor.rect = Qt.rect((w.width - panelW) / 2, w.height + gap, 1, 1)
    }

    // Auto-hide: while the popup is on screen (including its slide-out) the mouse is over the
    // popup window, not the bar, so tell BarVisibility to keep the bar shown. Same pattern as
    // ExtraButtons.qml.
    readonly property bool holdingBar: popup.visible
    onHoldingBarChanged: BarVisibility.holdCount += holdingBar ? 1 : -1
    Component.onDestruction: if (holdingBar) BarVisibility.holdCount -= 1

    function toggle(): void {
        if (!popupOpen) place()
        popupOpen = !popupOpen
    }

    // ── Bar icon ────────────────────────────────────────────
    Grid {
        id: row
        anchors.centerIn: parent
        flow: Grid.LeftToRight
        columns: BarState.vertical ? 1 : 2
        spacing: BarState.vertical ? 2 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Text {
            text: root.icon
            color: root.color
            font { family: Theme.font; pixelSize: Theme.fontSize + 6 }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }
        Text {
            visible: root.active
            text: PomodoroService.timeText
            color: root.color
            font { family: Theme.font; pixelSize: BarState.vertical ? Theme.fontSize - 3 : Theme.fontSize; bold: true }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }

    // Click outside closes it (the bar window is included so the icon click doesn't close-then-reopen)
    HyprlandFocusGrab {
        windows: [popup, root.QsWindow.window]
        active: root.popupOpen
        onCleared: root.popupOpen = false
    }

    // ── Popup ───────────────────────────────────────────────
    PopupWindow {
        id: popup
        anchor.window: root.QsWindow.window
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        anchor.adjustment: PopupAdjustment.Slide

        // Stays mapped while the slide-out animation plays, then unmaps
        visible: root.popupOpen || root.slideT > 0.001
        implicitWidth: root.panelW
        implicitHeight: panel.expandedH
        color: "transparent"

        // Only the card takes clicks; the transparent room reserved for the open submenu doesn't
        mask: Region { item: panel }

        Item {
            anchors.fill: parent
            clip: true

            PomodoroPanel {
                id: panel
                watching: root.popupOpen
                width: parent.width
                x: BarState.vertical ? -(1 - root.slideT) * width : 0
                y: BarState.vertical ? 0 : -(1 - root.slideT) * height
                opacity: Math.min(1, root.slideT * 2.5)
            }
        }
    }
}
