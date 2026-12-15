import QtQuick

// Bar button for the notification history.
//   left click  -> open / close the history panel
//   right click -> toggle Do Not Disturb
// The glyph turns into a crossed-out bell while DND is on, and a small badge
// counts what arrived since you last opened the panel.
Item {
    id: bell

    implicitWidth: 22
    implicitHeight: 22

    readonly property bool hovered: area.containsMouse

    // Auto-hide: while the history panel is open the mouse is on the panel, not on the bar,
    // so tell the auto-hide logic to keep the bar on screen.
    readonly property bool busy: NotifState.historyOpen
    onBusyChanged: BarVisibility.holdCount += busy ? 1 : -1
    Component.onDestruction: if (busy) BarVisibility.holdCount -= 1

    Text {
        anchors.centerIn: parent
        text: NotifState.dnd ? "\uf1f6" : "\uf0f3"   // bell-slash / bell (Nerd Font)
        font.family: Theme.font
        font.pixelSize: Theme.fontSize + 2
        color: (NotifState.historyOpen || bell.hovered) ? Theme.fg : Theme.dim
        scale: area.pressed ? 0.85 : 1
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        visible: NotifState.unread > 0
        x: parent.width - width   // top-right corner of the bell
        y: 0
        width: Math.max(height, badge.implicitWidth + 6)
        height: 13
        radius: height / 2
        color: Theme.pop
        // pops in when something arrives
        scale: NotifState.unread > 0 ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }

        Text {
            id: badge
            anchors.centerIn: parent
            text: NotifState.unread > 9 ? "9+" : NotifState.unread
            color: Theme.bg
            font.family: Theme.font
            font.pixelSize: 9
            font.bold: true
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                NotifState.manualDnd = !NotifState.manualDnd;
            else
                NotifState.toggleHistory();
        }
    }
}
