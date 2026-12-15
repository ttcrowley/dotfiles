import QtQuick

// One audio row:  [optional name] [pill slider with the mute icon on its cap] [percent]
// Used for the output, the microphone and every app in the quick-settings panel.
// The icon sits on the round cap of the pill: click it to mute.
Item {
    id: r

    property string icon: ""
    property string label: ""
    property int labelWidth: 0          // 0 = no name column
    property real value: 0              // 0..1 (can be above 1 for boosted nodes)
    property bool muted: false
    property int pillHeight: 34         // same height for output, mic and every app
    signal toggleMute()
    signal moved(real v)

    implicitHeight: pillHeight

    Text {
        id: name
        visible: r.labelWidth > 0
        width: visible ? r.labelWidth : 0
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: r.label
        elide: Text.ElideRight
        color: r.muted ? Theme.dim : Theme.fg
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
    }

    PillSlider {
        anchors {
            left: name.right
            leftMargin: r.labelWidth > 0 ? 10 : 0
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        height: r.pillHeight
        value: r.value
        muted: r.muted
        icon: r.icon
        valueText: Math.round(r.value * 100) + "%"   // shown inside the pill while it changes
        onMoved: v => r.moved(v)
        onIconClicked: r.toggleMute()
    }
}
