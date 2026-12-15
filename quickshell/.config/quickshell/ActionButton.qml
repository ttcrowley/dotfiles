import QtQuick

Rectangle {
    id: ab

    property string glyph
    property string label
    signal clicked()

    // 0..1, eased: drives the fill brightness and the icon color
    property real lift: abArea.containsMouse ? 1 : 0
    Behavior on lift { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

    height: 36
    radius: 12
    scale: abArea.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

    border { width: 1; color: Qt.alpha(Theme.border, 0.45 + 0.35 * ab.lift) }
    gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.alpha(Theme.fg, 0.06 + 0.06 * ab.lift) }
        GradientStop { position: 1.0; color: Qt.alpha(Theme.fg, 0.02 + 0.04 * ab.lift) }
    }

    Row {
        anchors.centerIn: parent
        spacing: 8

        Text {
            text: ab.glyph
            color: Qt.tint(Theme.dim, Qt.alpha(Theme.fg, ab.lift))
            font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
        }
        Text {
            text: ab.label
            color: Theme.fg
            font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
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
