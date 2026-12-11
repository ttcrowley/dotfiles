import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

// Hover preview above the dock: live thumbnails of an app's open windows.
//   click a thumbnail -> focus that window
//   x on a thumbnail  -> close that window
// Collapses to nothing (and the captures stop) whenever `windows` is empty.
Rectangle {
    id: root

    property var windows: []        // Toplevels of the app being hovered
    property real centerX: 0        // where to center the card, in the dock window's coordinates
    property real dockTop: 0        // y of the dock's top edge
    property real areaWidth: 0      // width of the dock window, to keep the card on screen

    property int thumbW: 200
    property int thumbH: 112
    property int maxThumbs: 4
    property int gap: 14            // space between the card and the dock

    signal hoverChanged(bool hovered)   // the mouse entered / left the card
    signal picked()                     // a thumbnail was clicked

    readonly property bool live: windows.length > 0
    readonly property var shown: live ? Array.from(windows).slice(0, maxThumbs) : []
    readonly property int extra: live ? Math.max(0, windows.length - maxThumbs) : 0

    // fades in; closing is instant (the card has zero size by then)
    property real appear: live ? 1 : 0
    Behavior on appear { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    visible: appear > 0.001
    opacity: appear
    // zero size while closed, so the invisible card never blocks clicks (it is in the input mask)
    width: live ? strip.implicitWidth + 24 : 0
    height: live ? strip.implicitHeight + 24 : 0
    x: Math.max(8, Math.min(areaWidth - width - 8, centerX - width / 2))
    y: dockTop - height - gap + (1 - appear) * 8

    radius: Theme.radius
    color: Theme.bg
    border.width: 1
    border.color: Theme.border

    HoverHandler { onHoveredChanged: root.hoverChanged(hovered) }

    Row {
        id: strip
        x: 12
        y: 12
        spacing: 10

        Repeater {
            model: root.shown

            delegate: Item {
                id: cell
                required property var modelData     // a Toplevel

                width: root.thumbW
                height: root.thumbH + 28

                // frame + live capture
                Rectangle {
                    id: frame
                    width: parent.width
                    height: root.thumbH
                    radius: 8
                    color: Theme.surface
                    border.width: 1
                    border.color: cellArea.containsMouse ? Theme.muted
                                : cell.modelData.activated ? Theme.accent
                                : Theme.border
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 7
                        color: "transparent"

                        // letterboxed: keeps the window's own aspect ratio inside the frame
                        ScreencopyView {
                            id: sc
                            anchors.centerIn: parent
                            captureSource: cell.modelData
                            live: true
                            readonly property real aspect:
                                (hasContent && sourceSize.height > 0) ? sourceSize.width / sourceSize.height : 16 / 9
                            width: Math.min(parent.width, parent.height * aspect)
                            height: width / aspect
                        }
                    }

                    // until the first frame arrives (or if the capture isn't available)
                    Text {
                        anchors.centerIn: parent
                        visible: !sc.hasContent
                        text: "\uf2d0"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: 24 }
                    }
                }

                Text {
                    x: 2
                    y: frame.height + 8
                    width: parent.width - 4
                    text: cell.modelData.title || ""
                    elide: Text.ElideRight
                    color: cell.modelData.activated ? Theme.fg : Theme.muted
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                }

                MouseArea {
                    id: cellArea
                    anchors.fill: frame
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        cell.modelData.activate()
                        root.picked()
                    }
                }

                // close button, only while the thumbnail is hovered (declared after the
                // MouseArea above so it gets the click first)
                Rectangle {
                    x: frame.width - width - 6
                    y: 6
                    width: 20
                    height: 20
                    radius: 10
                    color: closeArea.containsMouse ? Theme.warn : Theme.bg
                    border.width: 1
                    border.color: Theme.border
                    opacity: (cellArea.containsMouse || closeArea.containsMouse) ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "\uf00d"
                        color: closeArea.containsMouse ? Theme.bg : Theme.muted
                        font { family: Theme.font; pixelSize: 10 }
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cell.modelData.close()
                    }
                }
            }
        }

        // more windows than thumbnails
        Item {
            visible: root.extra > 0
            width: 44
            height: root.thumbH
            Text {
                anchors.centerIn: parent
                text: "+" + root.extra
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
        }
    }
}
