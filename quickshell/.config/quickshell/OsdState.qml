pragma Singleton
import Quickshell
import QtQuick

// Small shared flags for the on-screen displays.
Singleton {
    // True while the quick-settings panel is open. It already shows its own sliders for the
    // same values, so the volume OSD stays quiet meanwhile.
    property bool barVolumeActive: false

    // True while the pointer is over the bar's volume icon: the OSD stays up until it leaves.
    property bool volumeHold: false

    // Speaker glyph with 5 stages (Nerd Font Material Design icons, written as surrogate pairs):
    //   muted, 0 %, low, medium, high
    function speakerGlyph(muted, vol) {
        if (muted)      return "\uDB81\uDF5F"   // volume-mute  (speaker with x)
        if (vol < 0.005) return "\uDB81\uDD81"  // volume-off   (speaker, slashed)
        if (vol < 0.34) return "\uDB81\uDD7F"   // volume-low   (1 wave)
        if (vol < 0.67) return "\uDB81\uDD80"   // volume-medium(2 waves)
        return "\uDB81\uDD7E"                   // volume-high  (3 waves)
    }
}
