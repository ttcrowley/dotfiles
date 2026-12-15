import QtQuick

// A number that rolls: the old text leaves, the new one comes in (up or down with the change)
Item {
    id: roll
    property string text: ""
    property color color: Theme.bg
    property real pixelSize: 40
    property string shown: text
    property string leaving: ""
    property real dir: 1
    property real k: 1
    implicitHeight: pixelSize * 1.4
    clip: true

    onTextChanged: {
        if (text === shown) return
        leaving = shown
        dir = (Number(text) < Number(leaving)) ? -1 : 1
        shown = text
        roll.k = 0
        anim.restart()
    }
    NumberAnimation { id: anim; target: roll; property: "k"; from: 0; to: 1; duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.3 }

    Text {
        width: roll.width; height: roll.height
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        y: roll.dir * (1 - roll.k) * roll.height
        text: roll.shown
        color: roll.color
        font { family: Theme.font; pixelSize: roll.pixelSize; bold: true }
    }
    Text {
        width: roll.width; height: roll.height
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        y: -roll.dir * roll.k * roll.height
        opacity: Math.max(0, 1 - roll.k * 1.6)
        text: roll.leaving
        color: roll.color
        font { family: Theme.font; pixelSize: roll.pixelSize; bold: true }
    }
}
