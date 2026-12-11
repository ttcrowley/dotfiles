import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

Grid {
    id: root
    flow: Grid.LeftToRight
    columns: BarState.vertical ? 1 : 2
    spacing: 0
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real vol: Math.min(1, sink?.audio?.volume ?? 0)
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool open: hover.hovered || sliderArea.pressed

    PwObjectTracker { objects: [root.sink] }

    // While this widget is open it shows its own slider, so the volume OSD stays quiet
    Binding { target: OsdState; property: "barVolumeActive"; value: true; when: root.open }

    function setVol(v) {
        if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(1, v))
    }

    // Detects the pointer over the whole widget without stealing clicks
    HoverHandler { id: hover }

    // Scroll anywhere on the widget to change volume
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const step = 0.05
            root.setVol(root.vol + (event.angleDelta.y > 0 ? step : -step))
        }
    }

    // Icon: left click = mute, right click = pavucontrol
    Text {
        id: icon
        text: root.muted ? "\uf026" : root.vol < 0.5 ? "\uf027" : "\uf028"
        color: root.muted ? Theme.warn
             : iconArea.containsMouse ? Theme.fg
             : Theme.dim
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        font { family: Theme.font; pixelSize: Theme.fontSize }

        MouseArea {
            id: iconArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Quickshell.execDetached(["pavucontrol"])
                else if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
            }
        }
    }

    // Collapsible part: slider (horizontal or vertical) + percentage
    Item {
        id: extra
        clip: true
        // Horizontal: grows sideways. Vertical: grows downwards (slider + % label).
        width: BarState.vertical ? content.implicitWidth : (root.open ? content.implicitWidth : 0)
        height: BarState.vertical ? (root.open ? content.implicitHeight : 0) : icon.implicitHeight
        opacity: root.open ? 1 : 0

        Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

        Grid {
            id: content
            columns: BarState.vertical ? 1 : 2
            spacing: BarState.vertical ? 6 : 8
            leftPadding: BarState.vertical ? 0 : 8
            topPadding: BarState.vertical ? 4 : 0
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            anchors.verticalCenter: parent.verticalCenter

            // Slider: left to right on a horizontal bar, bottom (0%) to top on a vertical bar
            Item {
                id: slider
                readonly property bool vert: BarState.vertical
                readonly property int handleSize: 12
                // How far the handle can travel along the slider
                readonly property real travel: (vert ? height : width) - handleSize

                width: vert ? 36 : 90
                height: vert ? 80 : 18

                Rectangle {
                    id: track
                    x: slider.vert ? (slider.width - width) / 2 : 0
                    y: slider.vert ? 0 : (slider.height - height) / 2
                    width: slider.vert ? 4 : slider.width
                    height: slider.vert ? slider.height : 4
                    radius: 2
                    color: Theme.surface

                    // Fill: from the left / bottom up to the centre of the handle
                    Rectangle {
                        readonly property real len: root.vol * slider.travel + slider.handleSize / 2
                        width: slider.vert ? parent.width : len
                        height: slider.vert ? len : parent.height
                        y: slider.vert ? parent.height - height : 0
                        radius: 2
                        color: root.muted ? Theme.dim : Theme.pop
                    }
                }

                Rectangle {
                    id: handle
                    width: slider.handleSize
                    height: slider.handleSize
                    radius: width / 2
                    x: slider.vert ? (slider.width - width) / 2 : root.vol * slider.travel
                    y: slider.vert ? slider.travel * (1 - root.vol) : (slider.height - height) / 2
                    color: root.muted ? Theme.muted : Theme.fg
                }

                MouseArea {
                    id: sliderArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    function update(mouse) {
                        const half = slider.handleSize / 2
                        root.setVol(slider.vert ? 1 - (mouse.y - half) / slider.travel
                                                : (mouse.x - half) / slider.travel)
                    }

                    onPressed: mouse => update(mouse)
                    onPositionChanged: mouse => { if (pressed) update(mouse) }
                }
            }

            // Percentage (fixed width so the bar does not jiggle while dragging)
            Text {
                width: 36
                text: Math.round(root.vol * 100) + "%"
                color: Theme.muted
                horizontalAlignment: BarState.vertical ? Text.AlignHCenter : Text.AlignRight
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
        }
    }
}
