import Quickshell
import Quickshell.Wayland
import QtQuick

// The one popup panel of the shell: calendar, now playing, quick settings...
// A floating SoftCard (shadow, soft gradient, hairline) that sits just off the bar, centered
// on the widget it belongs to (kept inside the screen), and grows out of that widget while it
// fades in. Click outside or press Esc to close.
//
// How it works: it is a full-screen transparent overlay window with the card inside it, like
// the quick-settings panel always was. (The old version was a PopupWindow anchored to the bar,
// whose first position was sometimes a few pixels off.) The position is read from the widget
// once, when the panel opens, so it never drifts.
//
// Usage: SlidePopup { anchorItem: root; barWindow: root.QsWindow.window
//                     contentWidth: 280; contentHeight: col.implicitHeight + 2 * padding
//                     Column { id: col; anchors.fill: parent; ... } }
PanelWindow {
    id: popup

    // The bar widget this popup belongs to, and the bar's window (root.QsWindow.window).
    // Both optional: without them the panel is pinned to the far screen edge next to the bar
    // (top-right on a horizontal bar, bottom-left on a vertical one), e.g. the notification history.
    property Item anchorItem: null
    property var barWindow: null
    property bool open: false
    // Dock beside the right-edge power sidebar instead of under the bar: the card sits
    // `rightInset` px from the right screen edge, vertically centered, growing out of its right side.
    property bool dockRight: false
    property int rightInset: 0
    property int contentWidth: 260
    property int contentHeight: 256
    // Height of the visible card. Defaults to contentHeight; a popup can animate it
    // (e.g. a section that expands) without resizing the window.
    property real panelHeight: contentHeight
    property int cornerRadius: Theme.radius + 6
    property int padding: 18               // between the card edge and your content
    property int openDuration: Theme.animSlow
    property int closeDuration: Theme.animMed

    default property alias contentData: body.data

    // 0 = hidden, 1 = open (kept for popups that read it)
    readonly property real slide: card.opacity

    readonly property bool vertical: BarState.vertical
    readonly property real screenW: (barWindow?.screen ?? popup.screen)?.width ?? width
    readonly property real screenH: (barWindow?.screen ?? popup.screen)?.height ?? height
    // Keys other than Esc (which closes the panel) are handed to the content
    signal keyPressed(var event)

    // Centre of the widget in screen coordinates, taken when the panel opens
    property real anchorX: 0
    property real anchorY: 0
    function place() {
        if (!anchorItem) {            // no widget: pin to the far edge
            anchorX = screenW
            anchorY = screenH
            return
        }
        const p = anchorItem.mapToItem(null, anchorItem.width / 2, anchorItem.height / 2)
        anchorX = p.x + (barWindow?.margins?.left ?? 0)
        anchorY = p.y + (barWindow?.margins?.top ?? 0)
    }
    onOpenChanged: {
        if (open) {
            place()
            Qt.callLater(() => keys.forceActiveFocus())
        }
    }

    // Stay mapped until the fade-out finishes
    visible: open || card.opacity > 0.01
    screen: barWindow?.screen ?? null
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: popup.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Click outside closes
    MouseArea {
        anchors.fill: parent
        enabled: popup.open
        onClicked: popup.open = false
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) popup.open = false
            else popup.keyPressed(event)
            event.accepted = true
        }
    }

    SoftCard {
        id: card
        width: popup.contentWidth
        height: popup.panelHeight
        radius: popup.cornerRadius
        clipContent: true

        // Horizontal bar: just below it, centered on the widget. Vertical bar: just to its
        // right, centered on the widget. Always at least 12px from the screen edges.
        x: popup.dockRight
            ? popup.screenW - width - popup.rightInset
            : popup.vertical
            ? (popup.barWindow?.width ?? 40) + 16
            : Math.max(12, Math.min(popup.anchorX - width / 2, popup.screenW - width - 12))
        y: popup.dockRight
            ? Math.max(12, (popup.screenH - height) / 2)
            : popup.vertical
            ? Math.max(12, Math.min(popup.anchorY - height / 2, popup.screenH - height - 12))
            : (popup.barWindow?.height ?? 34) + 10

        opacity: popup.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

        // Grows out of the point next to the widget
        property real grow: popup.open ? 1 : 0.94
        Behavior on grow {
            NumberAnimation {
                duration: popup.open ? popup.openDuration : popup.closeDuration
                easing.type: popup.open ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: 0.8
            }
        }
        transform: Scale {
            xScale: card.grow
            yScale: card.grow
            origin.x: popup.dockRight ? card.width : popup.vertical ? 0 : Math.max(0, Math.min(card.width, popup.anchorX - card.x))
            origin.y: popup.dockRight ? card.height / 2
                : popup.vertical ? Math.max(0, Math.min(card.height, popup.anchorY - card.y)) : 0
        }

        // Swallows clicks on the card itself
        MouseArea { anchors.fill: parent }

        Item {
            id: body
            anchors.fill: parent
            anchors.margins: popup.padding
        }
    }
}
