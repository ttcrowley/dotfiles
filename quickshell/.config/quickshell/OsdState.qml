pragma Singleton
import Quickshell
import QtQuick

// Small shared flags for the on-screen displays.
Singleton {
    // True while the bar's volume widget is hovered, dragged or scrolled. It already shows
    // its own slider for the same value, so the volume OSD stays quiet meanwhile.
    property bool barVolumeActive: false
}
