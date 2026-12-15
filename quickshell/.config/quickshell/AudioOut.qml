pragma Singleton
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// Which sink the volume sliders (bar, quick settings, OSD) should drive.
//
// With EasyEffects the default sink is the virtual "easyeffects_sink", and changing its
// volume does not change what you hear: the loudness is set on the real device behind it.
// So when the default sink is an EasyEffects one, the sliders drive the real output instead.
// Without EasyEffects this is simply the default sink, same as before.
Singleton {
    id: root

    // Optional: pin the real output by its node.name if the automatic pick is wrong, e.g.
    //   "alsa_output.pci-0000_00_1f.3.analog-stereo"
    // Find it with:  wpctl inspect <sink id> | grep node.name
    property string pinnedName: ""

    readonly property var def: Pipewire.defaultAudioSink

    function isEffects(n) { return !!n && /easyeffects|^ee_/i.test(n.name ?? "") }
    function isHdmi(n) { return /hdmi/i.test((n.name ?? "") + " " + (n.description ?? "")) }

    readonly property var devices: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && !isEffects(n))

    readonly property var target: {
        if (!isEffects(def)) return def
        if (pinnedName) {
            const p = devices.find(n => n.name === pinnedName)
            if (p) return p
        }
        // otherwise: first non-HDMI device (speakers / headphones), then any device
        return devices.find(n => !isHdmi(n)) ?? devices[0] ?? def
    }

    PwObjectTracker { objects: [root.def, root.target] }
}
