import QtQuick

Rectangle {
    id: btn
    property string label: ""
    property string kind: "fn"   // num | fn | eq
    signal clicked()

    radius: Math.max(4, Theme.radius - 6)
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: btn.radius
        visible: btn.kind !== "eq"
        color: Theme.surface
        opacity: btn.kind === "num" ? 1 : 0.55
    }
    Rectangle {
        anchors.fill: parent
        radius: btn.radius
        visible: btn.kind === "eq"
        color: Theme.accent
    }
    Rectangle {
        anchors.fill: parent
        radius: btn.radius
        color: btn.kind === "eq" ? Theme.bg : Theme.fg
        opacity: ma.pressed ? 0.18 : (ma.containsMouse ? 0.08 : 0)
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }
    Text {
        anchors.centerIn: parent
        text: btn.label
        color: btn.kind === "eq" ? Theme.bg : Theme.fg
        font.family: Theme.font
        font.pixelSize: Theme.fontSize + (btn.kind === "num" ? 3 : 1)
        font.bold: btn.kind === "num"
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        onClicked: btn.clicked()
    }
}
