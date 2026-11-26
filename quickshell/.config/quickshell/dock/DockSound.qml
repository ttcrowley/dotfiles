pragma Singleton
import QtQuick
import QtMultimedia

// Shared UI sounds for the dock. One SoundEffect, so the wav is loaded once.
// Needs qt6-multimedia (Arch: `sudo pacman -S qt6-multimedia`).
Item {
    id: root

    property bool enabled: true
    property real volume: 0.10       // very subtle; raise to taste (0..1)
    property int minGap: 45          // ms, so sweeping across the dock doesn't machine-gun

    property double _last: 0

    function hover(): void {
        if (!enabled) return;
        const now = Date.now();
        if (now - _last < minGap) return;
        _last = now;
        thock.play();
    }

    SoundEffect {
        id: thock
        source: Qt.resolvedUrl("hover.wav")
        volume: root.volume
    }
}
