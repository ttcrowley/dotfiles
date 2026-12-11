import QtQuick

// One audio row:  [mute icon] [optional name] [slider] [percent]
// Used for the output, the microphone and every app in the quick-settings panel.
Item {
    id: r

    property string icon: ""
    property string label: ""
    property int labelWidth: 0          // 0 = no name column
    property real value: 0              // 0..1 (can be above 1 for boosted nodes)
    property bool muted: false
    signal toggleMute()
    signal moved(real v)

    implicitHeight: 28

    Text {
        id: ic
        width: 26
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        text: r.icon
        color: r.muted ? Theme.warn : (icArea.containsMouse ? Theme.fg : Theme.dim)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        font { family: Theme.font; pixelSize: Theme.fontSize + 1 }

        MouseArea {
            id: icArea
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: r.toggleMute()
        }
    }

    Text {
        id: name
        visible: r.labelWidth > 0
        width: visible ? r.labelWidth : 0
        anchors.left: ic.right
        anchors.leftMargin: visible ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: r.label
        elide: Text.ElideRight
        color: Theme.fg
        font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
    }

    PanelSlider {
        anchors {
            left: name.right
            leftMargin: 8
            right: pct.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        value: r.value
        muted: r.muted
        onMoved: v => r.moved(v)
    }

    Text {
        id: pct
        width: 40
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: Math.round(r.value * 100) + "%"
        color: r.muted ? Theme.dim : Theme.muted
        font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
    }
}
