import QtQuick

Rectangle {
    id: ab

    property string glyph
    property string label
    signal clicked()

    height: 32
    radius: Theme.radiusSmall
    color: abArea.containsMouse ? Theme.border : "transparent"
    border {
        width: 1
        color: Theme.border
    }

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Row {
        anchors.centerIn: parent
        spacing: 8

        Text {
            text: ab.glyph
            color: Theme.dim
            font {
                family: Theme.font
                pixelSize: Theme.fontSize - 1
            }
        }

        Text {
            text: ab.label
            color: Theme.fg
            font {
                family: Theme.font
                pixelSize: Theme.fontSize - 1
            }
        }
    }

    MouseArea {
        id: abArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ab.clicked()
    }
}
