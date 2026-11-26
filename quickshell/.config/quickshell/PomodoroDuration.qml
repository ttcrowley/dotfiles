import QtQuick

// "Focus length      −  25 min  +" — one slim row. Click the buttons or scroll over it.
// Locked (dimmed) while a session is running or paused.
Item {
    id: root

    property string label: "Focus"
    property int value: 25
    property int from: 5
    property int to: 120
    property int step: 5
    property bool locked: false
    signal adjust(int delta)

    height: 26
    opacity: locked ? 0.45 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.animMed } }

    Text {
        anchors.left: parent.left
        anchors.right: stepper.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.label
        color: Theme.muted
        font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
    }

    Row {
        id: stepper
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: minusArea.containsMouse ? Theme.border : Theme.surface
            opacity: root.value > root.from ? 1 : 0.4
            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Text {
                anchors.centerIn: parent
                text: "\uf068"
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 4 }
            }
            MouseArea {
                id: minusArea
                anchors.fill: parent
                enabled: !root.locked
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.adjust(-root.step)
            }
        }

        Text {
            width: 38
            height: 24
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.value + "m"
            color: Theme.fg
            font { family: Theme.font; pixelSize: Theme.fontSize - 1; bold: true }
        }

        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: plusArea.containsMouse ? Theme.border : Theme.surface
            opacity: root.value < root.to ? 1 : 0.4
            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Text {
                anchors.centerIn: parent
                text: "\uf067"
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 4 }
            }
            MouseArea {
                id: plusArea
                anchors.fill: parent
                enabled: !root.locked
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.adjust(root.step)
            }
        }
    }

    WheelHandler {
        enabled: !root.locked
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.adjust(event.angleDelta.y > 0 ? root.step : -root.step)
    }
}
