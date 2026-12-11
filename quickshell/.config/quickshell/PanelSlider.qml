import QtQuick

// Horizontal slider, 0 to 1: grey track, colored fill, round handle.
// Click or drag to set it, mouse wheel for +/- 5 %. moved() is emitted for user input only,
// so the owner decides what to do with the value (no binding loops with PipeWire).
Item {
    id: s

    property real value: 0
    property bool muted: false
    signal moved(real v)

    readonly property int handleSize: 12
    readonly property real travel: Math.max(1, width - handleSize)
    readonly property real shown: Math.max(0, Math.min(1, value))

    implicitWidth: 120
    implicitHeight: 18

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Theme.border

        Rectangle {
            width: s.shown * s.travel + s.handleSize / 2
            height: parent.height
            radius: 2
            color: s.muted ? Theme.dim : Theme.pop
            Behavior on width {
                enabled: !area.pressed
                NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
            }
        }
    }

    Rectangle {
        width: s.handleSize
        height: s.handleSize
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: s.shown * s.travel
        color: s.muted ? Theme.muted : Theme.fg
    }

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        function update(mouse) {
            s.moved(Math.max(0, Math.min(1, (mouse.x - s.handleSize / 2) / s.travel)))
        }
        onPressed: mouse => update(mouse)
        onPositionChanged: mouse => { if (pressed) update(mouse) }
        onWheel: wheel => s.moved(Math.max(0, Math.min(1, s.shown + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
