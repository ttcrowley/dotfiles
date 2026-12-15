import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick

// On-screen display for output volume / mute and microphone mute.
// A pill (the same PillSlider as quick settings) at the bottom center of the focused monitor.
// It reacts to the PipeWire default sink and source themselves, so it works for the wpctl
// keybinds, the bar icon (scroll / click), pavucontrol, EasyEffects, anything.
// While the pointer rests on the bar's volume icon (OsdState.volumeHold) it stays up.
Scope {
    id: root

    readonly property var sink: AudioOut.target   // the real output when EasyEffects is the default
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property bool silent: muted || vol < 0.005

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
        onTriggered: { if (!OsdState.volumeHold) root.shown = false }
    }

    function show(k) {
        if (!ready) return
        // the quick-settings panel is open and already showing this value
        if (k === "volume" && OsdState.barVolumeActive) return
        kind = k
        shown = true
        hideTimer.restart()
    }

    // Hovering the bar's volume icon: show right away (even before any change), keep it up
    // while hovered, then let the normal timeout run once the pointer leaves.
    Connections {
        target: OsdState
        function onVolumeHoldChanged() {
            if (OsdState.volumeHold) {
                root.kind = "volume"
                root.shown = true
                hideTimer.stop()
            } else {
                hideTimer.restart()
            }
        }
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

            // transparent room around the card for its soft shadow
            readonly property int pad: 40
            anchors { bottom: true }
            margins { bottom: root.bottomMargin - pad }
            implicitWidth: card.width + pad * 2
            implicitHeight: card.height + 14 + pad * 2
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // empty input region: clicks go straight through to the window underneath
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-osd"

            SoftCard {
                id: card
                width: 300
                height: 50
                radius: height / 2
                depth: 1.4
                anchors.horizontalCenter: parent.horizontalCenter

                // grows out of its bottom edge while fading in, shrinks back while fading out
                y: win.pad
                transformOrigin: Item.Bottom
                scale: root.shown ? 1 : 0.94
                opacity: root.shown ? 1 : 0
                Behavior on scale { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
                Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

                // Volume: the quick-settings pill. The icon sits on the cap; the percentage is
                // inside the fill, invisible at rest and fading in softly on each change.
                Item {
                    visible: root.kind === "volume"
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }

                    PillSlider {
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        height: 34
                        value: Math.min(1, root.vol)
                        muted: root.silent
                        icon: OsdState.speakerGlyph(root.muted, root.vol)
                        valueText: Math.round(root.vol * 100) + "%"
                    }
                }

                // Microphone: just the state
                Item {
                    visible: root.kind === "mic"
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }

                    Text {
                        id: micGlyph
                        width: 34
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: root.micMuted ? "\uf131" : "\uf130"
                        color: root.micMuted ? Theme.warn : Theme.fg
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        font { family: Theme.font; pixelSize: Theme.fontSize + 6 }
                    }
                    Text {
                        anchors {
                            left: micGlyph.right
                            leftMargin: 10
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
