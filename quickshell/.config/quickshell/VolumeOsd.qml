import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick

// On-screen display for output volume / mute and microphone mute.
// A small pill at the bottom center of the focused monitor. It reacts to the PipeWire
// default sink and source themselves, so it works for the wpctl keybinds, the bar slider,
// pavucontrol, EasyEffects, anything.
Scope {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false

    property int hideDelay: 1600    // ms the pill stays after the last change
    property int bottomMargin: 72   // distance from the bottom edge

    property string kind: "volume"  // "volume" or "mic"
    property bool shown: false

    // Ignore the burst of "changes" that PipeWire reports at startup and whenever the
    // default device switches (the new device's values load in), so only real changes show.
    property bool ready: false
    onSinkChanged: { ready = false; readyTimer.restart() }
    onSourceChanged: { ready = false; readyTimer.restart() }
    Timer {
        id: readyTimer
        running: true
        interval: 1500
        onTriggered: root.ready = true
    }

    Timer {
        id: hideTimer
        interval: root.hideDelay
        onTriggered: root.shown = false
    }

    function show(k) {
        if (!ready) return
        // the bar's volume widget is open and already showing this value
        if (k === "volume" && OsdState.barVolumeActive) return
        kind = k
        shown = true
        hideTimer.restart()
    }

    // Keeps the nodes bound so their audio properties are populated
    PwObjectTracker { objects: [root.sink, root.source] }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() { root.show("volume") }
        function onMutedChanged() { root.show("volume") }
    }
    Connections {
        target: root.source?.audio ?? null
        function onMutedChanged() { root.show("mic") }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            // Only the monitor that has focus shows it
            readonly property bool onFocusedScreen:
                Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name === modelData.name : true

            // stays mapped until the fade-out has finished
            visible: onFocusedScreen && (root.shown || card.opacity > 0.01)

            anchors { bottom: true }
            margins { bottom: root.bottomMargin }
            implicitWidth: card.width
            implicitHeight: card.height + 14
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // empty input region: clicks go straight through to the window underneath
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-osd"

            Rectangle {
                id: card
                width: 300
                height: 52
                radius: Theme.radius
                color: Theme.surface
                border { color: Theme.border; width: 1 }
                anchors.horizontalCenter: parent.horizontalCenter

                // slides up while fading in, sinks back while fading out
                y: root.shown ? 0 : 14
                opacity: root.shown ? 1 : 0
                Behavior on y { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16

                    Text {
                        id: glyph
                        width: 26
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: root.kind === "mic" ? (root.micMuted ? "\uf131" : "\uf130")
                            : root.muted ? "\uf026"
                            : root.vol < 0.5 ? "\uf027" : "\uf028"
                        color: (root.kind === "mic" ? root.micMuted : root.muted) ? Theme.warn : Theme.fg
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        font { family: Theme.font; pixelSize: Theme.fontSize + 6 }
                    }

                    // Volume: bar + percentage ("Muted" while muted)
                    Item {
                        visible: root.kind === "volume"
                        anchors {
                            left: glyph.right
                            leftMargin: 14
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        height: 20

                        Rectangle {
                            id: track
                            anchors {
                                left: parent.left
                                right: label.left
                                rightMargin: 12
                                verticalCenter: parent.verticalCenter
                            }
                            height: 6
                            radius: 3
                            color: Theme.border

                            Rectangle {
                                height: parent.height
                                radius: 3
                                width: parent.width * Math.min(1, root.vol)
                                color: root.muted ? Theme.dim : Theme.pop
                                Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            }
                        }

                        Text {
                            id: label
                            width: 48
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: root.muted ? "Muted" : Math.round(root.vol * 100) + "%"
                            color: root.muted ? Theme.warn : Theme.muted
                            font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                        }
                    }

                    // Microphone: just the state
                    Text {
                        visible: root.kind === "mic"
                        anchors {
                            left: glyph.right
                            leftMargin: 14
                            verticalCenter: parent.verticalCenter
                        }
                        text: root.micMuted ? "Microphone muted" : "Microphone on"
                        color: root.micMuted ? Theme.warn : Theme.fg
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                }
            }
        }
    }
}
