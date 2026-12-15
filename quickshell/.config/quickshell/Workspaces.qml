import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets

// Workspaces as a single light strip.
//   - a thin stripe that fades into the bar at both ends
//   - a glow in the pop color rides along it to the focused workspace (spring physics: it
//     overshoots a little and settles, and stretches while it travels)
//   - when the workspace changes, a round badge morphs out of the strip with the number,
//     the number scrubs through the workspaces it passes, then the badge shrinks away
//   - a small tick marks each workspace that has windows; hover swells it, press squeezes it;
//     alerts keep the pulsing ring
// The strip is laid out horizontally and rotated 90 degrees on the vertical bar.
Item {
    id: root
    readonly property bool vertical: BarState.vertical

    // ── Tuning ──────────────────────────────────────────────
    readonly property real slot: 20        // distance between workspaces
    readonly property real pad: 10         // empty strip before the first / after the last one
    readonly property real thick: 5        // strip thickness (the glow never goes outside it)
    readonly property real cross: 28       // space across the bar (a bit more than the badge)
    readonly property real badgeSize: 26
    readonly property int badgeHoldMs: 1100

    // ── State ───────────────────────────────────────────────
    readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? -1
    readonly property var occupiedIds: Hyprland.workspaces.values.map(w => w.id)

    // ── Alerts ──────────────────────────────────────────────
    // Workspaces that want attention: { wsId: true }. Cleared when you visit them.
    property var alerts: ({})
    readonly property color alertColor: Theme.warn
    readonly property int pulseMs: 1100

    function alert(ws) {
        if (isNaN(ws) || ws === focusedId || alerts[ws] === true)
            return;
        alerts = Object.assign({}, alerts, { [ws]: true });
    }

    function clearAlert(ws) {
        if (alerts[ws] !== true)
            return;
        const next = Object.assign({}, alerts);
        delete next[ws];
        alerts = next;
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // A window opened (e.g. Obsidian on another workspace).
            // data = "address,workspaceName,class,title"
            if (event.name === "openwindow") {
                root.alert(parseInt(event.data.split(",")[1]));
            }
            // A window asked for attention. data = window address
            else if (event.name === "urgent") {
                const addr = event.data.trim().replace(/^0x/, "");
                const t = Hyprland.toplevels.values.find(
                    t => t.address.replace(/^0x/, "") === addr);
                if (t && t.workspace)
                    root.alert(t.workspace.id);
            }
        }
    }

    // 1-4 always, others only if focused / occupied
    readonly property var shown: {
        const ids = [];
        for (let i = 1; i <= 9; i++)
            if (i <= 6 || i === focusedId || occupiedIds.includes(i))
                ids.push(i);
        return ids;
    }
    readonly property int count: shown.length
    readonly property int focusedIdx: shown.indexOf(focusedId)
    readonly property real length: count * slot + pad * 2

    // ── Motion ──────────────────────────────────────────────
    // Fractional index of the glow. A spring, not a fixed-time ease: it overshoots and settles.
    property real pos: focusedIdx >= 0 ? focusedIdx : 0
    onFocusedIdxChanged: if (focusedIdx >= 0) pos = focusedIdx
    Behavior on pos {
        SpringAnimation { spring: 3.4; damping: 0.26; epsilon: 0.002 }
    }

    // 0 when the focused workspace isn't in the list (e.g. a special workspace)
    property real swell: focusedIdx >= 0 ? 1 : 0
    Behavior on swell { NumberAnimation { duration: Theme.animMed } }

    // How far the glow still has to travel: it stretches along the strip while moving
    readonly property real stretch: 1 + 0.8 * Math.min(2, Math.abs(pos - focusedIdx))

    function cx(i) { return pad + slot * (i + 0.5); }

    // ── Badge (number circle) ───────────────────────────────
    property bool ready: false
    Component.onCompleted: Qt.callLater(() => ready = true)

    property bool badgeOn: false
    property real badgeK: badgeOn ? 1 : 0
    Behavior on badgeK {
        NumberAnimation {
            duration: root.badgeOn ? 340 : 220
            easing.type: root.badgeOn ? Easing.OutBack : Easing.InCubic
            easing.overshoot: 2.2
        }
    }
    Timer { id: badgeTimer; interval: root.badgeHoldMs; onTriggered: root.badgeOn = false }

    onFocusedIdChanged: {
        clearAlert(focusedId);
        if (ready && focusedIdx >= 0) {
            badgeOn = true;
            badgeTimer.restart();
        }
    }

    // The number follows the glow, so a jump from 1 to 4 counts 1, 2, 3, 4 on the way
    readonly property int scrubIdx: Math.max(0, Math.min(count - 1, Math.round(pos)))
    readonly property int scrubId: shown[scrubIdx] ?? focusedId

    // ── Layout ──────────────────────────────────────────────
    implicitWidth: vertical ? cross : length
    implicitHeight: vertical ? length : cross

    property int hoverIdx: -1

    Item {
        id: track
        width: root.length
        height: root.cross
        anchors.centerIn: parent
        rotation: root.vertical ? 90 : 0

        // Strip: fades into the bar at both ends
        Rectangle {
            id: strip
            readonly property real edge: (root.pad + root.slot * 0.5) / root.length
            width: parent.width
            height: root.thick
            y: (parent.height - height) / 2
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;                  color: Qt.alpha(Theme.border, 0) }
                GradientStop { position: strip.edge;           color: Qt.alpha(Theme.border, 0.9) }
                GradientStop { position: 1 - strip.edge;       color: Qt.alpha(Theme.border, 0.9) }
                GradientStop { position: 1.0;                  color: Qt.alpha(Theme.border, 0) }
            }
        }

        // Glow: clipped to the strip, so it never spills outside it
        ClippingRectangle {
            id: glowClip
            width: parent.width
            height: root.thick
            y: (parent.height - height) / 2
            radius: height / 2
            color: "transparent"

            // Lit part of the strip
            Rectangle {
                readonly property real len: root.slot * 2.2 * root.stretch
                width: len
                height: parent.height
                x: root.cx(root.pos) - len / 2
                opacity: root.swell
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.alpha(Theme.pop, 0) }
                    GradientStop { position: 0.5; color: Qt.lighter(Theme.pop, 1.12) }
                    GradientStop { position: 1.0; color: Qt.alpha(Theme.pop, 0) }
                }
            }

            // Soft bloom on top (one cheap radial gradient)
            Shape {
                id: bloom
                readonly property real r: 14
                width: r * 2
                height: r * 2
                x: root.cx(root.pos) - r
                y: (glowClip.height - height) / 2
                opacity: root.swell
                transform: Scale { origin.x: bloom.r; origin.y: bloom.r; xScale: root.stretch; yScale: 1 }

                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: bloom.r; centerY: bloom.r; centerRadius: bloom.r
                        focalX: bloom.r; focalY: bloom.r
                        GradientStop { position: 0.0; color: Qt.alpha(Theme.pop, 0.45) }
                        GradientStop { position: 1.0; color: Qt.alpha(Theme.pop, 0) }
                    }
                    startX: 0; startY: 0
                    PathLine { x: bloom.width; y: 0 }
                    PathLine { x: bloom.width; y: bloom.height }
                    PathLine { x: 0; y: bloom.height }
                    PathLine { x: 0; y: 0 }
                }
            }
        }

        // Click targets + ticks
        Repeater {
            model: root.count

            delegate: MouseArea {
                id: ma
                required property int index
                readonly property int wsId: root.shown[index]
                readonly property bool focused: wsId === root.focusedId
                readonly property bool occupied: root.occupiedIds.includes(wsId)
                readonly property bool alerted: root.alerts[wsId] === true && !focused
                property real pulse: 0

                x: root.pad + root.slot * index
                width: root.slot
                height: root.cross
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.hoverIdx = index
                onExited: if (root.hoverIdx === index) root.hoverIdx = -1
                onClicked: Quickshell.execDetached([
                    "hyprctl", "dispatch",
                    'hl.dsp.focus({ workspace = "' + wsId + '" })'
                ])

                // Appears when a workspace shows up on demand (5-9)
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.animMed } }

                NumberAnimation on pulse {
                    from: 0; to: 1
                    duration: root.pulseMs
                    loops: Animation.Infinite
                    running: ma.alerted
                }

                Rectangle {
                    id: tick
                    readonly property real s: ma.alerted ? 5 : 3
                    anchors.centerIn: parent
                    width: s
                    height: s
                    radius: s / 2
                    color: ma.alerted ? root.alertColor : Theme.muted
                    // only workspaces with windows get a tick (it fades out under the glow);
                    // an empty one shows a faint dot just while the cursor is on it
                    opacity: ma.alerted ? 1
                           : ma.occupied ? Math.min(1, Math.abs(ma.index - root.pos) * 1.3)
                           : (ma.containsMouse ? 0.5 : 0)
                    Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                    // tactile: swells under the cursor, squeezes when pressed
                    scale: ma.pressed ? 0.6 : (ma.containsMouse ? 2 : 1)
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 3 } }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }

                // Expanding, fading ring for alerts
                Rectangle {
                    visible: ma.alerted
                    anchors.centerIn: parent
                    width: 5 + 12 * ma.pulse
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.5
                    border.color: root.alertColor
                    opacity: 1 - ma.pulse
                }
            }
        }

        // Badge with the workspace number: grows out of the strip, then shrinks back into it
        Rectangle {
            id: badge
            width: root.badgeSize
            height: root.badgeSize
            radius: width / 2
            x: root.cx(root.pos) - width / 2
            y: (parent.height - height) / 2
            color: Theme.pop
            visible: root.badgeK > 0.01
            scale: root.badgeK
            opacity: Math.min(1, root.badgeK * 1.6)

            Text {
                id: num
                anchors.centerIn: parent
                rotation: root.vertical ? -90 : 0      // keep the digit upright on the vertical bar
                text: root.scrubId
                color: Theme.bg
                font { family: Theme.font; pixelSize: Theme.fontSize; bold: true }

                // number scrubbing: every new digit pops in
                onTextChanged: if (root.badgeK > 0.01) bump.restart()
                SequentialAnimation {
                    id: bump
                    NumberAnimation { target: num; property: "scale"; to: 0.6; duration: 0 }
                    NumberAnimation { target: num; property: "scale"; to: 1; duration: 200; easing.type: Easing.OutBack; easing.overshoot: 3 }
                }
            }
        }
    }

    // Wheel over the strip (a bit larger than the strip itself) switches workspace
    Timer { id: wheelGate; interval: 120 }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        acceptedButtons: Qt.NoButton   // clicks still reach the ticks below
        onWheel: wheel => {
            if (wheelGate.running || wheel.angleDelta.y === 0) return
            wheelGate.restart()
            const dir = wheel.angleDelta.y > 0 ? "-1" : "+1"
            Quickshell.execDetached([
                "hyprctl", "dispatch",
                'hl.dsp.focus({ workspace = "' + dir + '" })'
            ])
        }
    }
}
