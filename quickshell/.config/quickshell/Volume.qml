import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// Bar volume: just the speaker icon. The volume OSD pill does the showing.
//   hover        = OSD stays up while the pointer is on the icon
//   scroll       = volume +/- 5 % (the OSD appears by itself, it follows PipeWire)
//   left click   = mute, right click = pavucontrol
Text {
    id: root

    readonly property var sink: AudioOut.target   // the real output when EasyEffects is the default
    readonly property real vol: Math.min(1, sink?.audio?.volume ?? 0)
    readonly property bool muted: sink?.audio?.muted ?? false

    PwObjectTracker { objects: [root.sink] }

    // Keeps the OSD visible while hovering the icon
    Binding { target: OsdState; property: "volumeHold"; value: true; when: iconArea.containsMouse }

    function setVol(v) {
        if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(1, v))
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.setVol(root.vol + (event.angleDelta.y > 0 ? 0.05 : -0.05))
    }

    text: OsdState.speakerGlyph(root.muted, root.vol)
    color: root.muted ? Theme.warn
         : iconArea.containsMouse ? Theme.fg
         : Theme.dim
    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    font { family: Theme.font; pixelSize: Theme.fontSize + 6 }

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
