import QtQuick

// Small pill button used in the notification history header.
Rectangle {
    id: hb

    property string label
    property bool active: false
    property int cornerRadius: -1       // -1 = fully round
    signal clicked

    implicitWidth: hbText.implicitWidth + 18
    implicitHeight: hbText.implicitHeight + 8
    radius: hb.cornerRadius >= 0 ? hb.cornerRadius : height / 2
    scale: hbArea.pressed ? 0.94 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

    // soft fill: a whisper of the text color, a glow of pop when active
    color: hb.active ? Qt.alpha(Theme.pop, hbArea.containsMouse ? 0.26 : 0.18)
                     : Qt.alpha(Theme.fg, hbArea.containsMouse ? 0.09 : 0.04)
    border.width: 1
    border.color: hb.active ? Qt.alpha(Theme.pop, 0.6) : Qt.alpha(Theme.border, hbArea.containsMouse ? 0.9 : 0.5)
    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

    Text {
        id: hbText
        anchors.centerIn: parent
        text: hb.label
        color: hb.active ? Theme.fg : Theme.muted
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 2
    }

    MouseArea {
        id: hbArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: hb.clicked()
    }
}
