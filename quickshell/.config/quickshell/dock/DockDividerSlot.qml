import QtQuick

// Divider that grows from the middle as part of the utils cascade.
Item {
    id: slot

    property int iconSize: 40
    property bool revealed: false
    property int revealDelay: 0
    property bool _shown: false

    width: 9
    height: iconSize + 20

    onRevealedChanged: {
        if (revealed) timer.restart();
        else { timer.stop(); _shown = false; }
    }

    Timer {
        id: timer
        interval: slot.revealDelay
        onTriggered: slot._shown = slot.revealed
    }

    Rectangle {
        anchors.centerIn: parent
        width: 1
        height: (slot.iconSize * 0.6) * (slot._shown ? 1 : 0)
        color: Theme.border
        opacity: slot._shown ? 1 : 0
        Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    }
}
