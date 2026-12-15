import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Widgets
import QtQuick
import Quickshell.Io

// Now playing (MPRIS). Sits left of the clock; only visible while a player is playing or paused.
//   bar          -> a small pill: round cover, animated bars while playing, elapsed time, title
//                   (on the vertical bar the same pill, turned 90 degrees)
//   left click   -> panel opens out of the bar: round cover, title, seek line, prev / play / next
//   middle click -> play / pause
// Works with anything that speaks MPRIS: Zen (YouTube, Spotify web...), Spotify, mpv with the
// mpv-mpris plugin, and so on. If several players are active the panel shows one chip each.
// The bars are decoration (MPRIS carries no audio data): they move while playing and settle
// when paused.
Item {
    id: root
    
    Process {
    id: cavaProc
    running: root.playing          // only analyse while audio is playing
    command: ["sh", "-c",
        "cfg=$(mktemp /tmp/qs-cava-XXXXXX.conf); " +
        "cat > \"$cfg\" << 'CAVAEOF'\n" +
        "[general]\n" +
        "bars=4\n" +               // match your Bars component's count
        "framerate=60\n" +
        "[output]\n" +
        "method=raw\n" +
        "raw_target=/dev/stdout\n" +
        "data_format=ascii\n" +
        "ascii_max_range=100\n" +
        "bar_delimiter=59\n" +     // semicolon
        "CAVAEOF\n" +
        "trap 'rm -f \"$cfg\"' EXIT; " +
        "exec cava -p \"$cfg\""
    ]
    stdout: SplitParser {
        splitMarker: "\n"
        onRead: line => {
            const vals = line.split(";").filter(s => s).map(Number);
            if (vals.length >= 4) {
                root.cavaLevels = vals.slice(0, 4).map(v => v / 100);
            }
        }
    }
}

    readonly property bool vertical: BarState.vertical
    // The bar pill shows "artist – title", cut to this many characters (then "…"),
    // so the pill stays small. Same limit in both orientations.
    property int maxChars: 22
    property bool showTitle: false
    // Vertical bar: the whole pill is the horizontal one turned by this angle.
    // 90 = reads top to bottom (cover on top). -90 = reads bottom to top (cover at the bottom).
    property int verticalTextAngle: 90
    
    //cava visualization bar
    property var cavaLevels: [0, 0, 0, 0]
    // cava stops while paused: drop the bars to rest instead of freezing them mid-air
    onPlayingChanged: if (!playing) cavaLevels = [0, 0, 0, 0]

    // ── Which player to show ───────────────────────────────
    // The one you picked in the panel, else whichever is playing, else one that is paused.
    readonly property var players: Mpris.players.values
    property var pinnedPlayer: null
    readonly property var player: {
        const list = players
        return list.find(p => p === pinnedPlayer && p.playbackState !== MprisPlaybackState.Stopped)
            ?? list.find(p => p.isPlaying)
            ?? list.find(p => p.playbackState === MprisPlaybackState.Paused)
            ?? null
    }
    readonly property var shownPlayers:
        players.filter(p => p.playbackState !== MprisPlaybackState.Stopped)
    
    readonly property bool hasPlayer: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || "Unknown title"
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string barText: artist !== "" ? artist + " – " + title : title
    readonly property string shortText:
        barText.length > maxChars ? barText.slice(0, maxChars - 1).trim() + "…" : barText

    readonly property bool canSeek:
        !!player && player.canSeek && player.positionSupported && player.lengthSupported

    // 0:51, 12:03, then "1h 05m" once it passes an hour (no "75:03")
    function fmt(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        if (s >= 3600) {
            const m = Math.floor((s % 3600) / 60)
            return Math.floor(s / 3600) + "h " + (m < 10 ? "0" : "") + m + "m"
        }
        const r = s % 60
        return Math.floor(s / 60) + ":" + (r < 10 ? "0" : "") + r
    }

    // Live streams (YouTube live, Twitch...) report NO length at all (seen with a YouTube live in
    // Zen: no mpris:length, position stuck near 0), or a zero / infinite / absurd one (> 24 h).
    // A normal video can also lack a length for a moment while it loads, so a player only counts
    // as live after it has stayed without a usable length for 2 seconds.
    readonly property bool noLength: !!player
        && (!player.lengthSupported || !isFinite(player.length)
            || player.length <= 0 || player.length > 86400)
    property bool live: false
    onNoLengthChanged: {
        if (noLength) liveDelay.restart()
        else { liveDelay.stop(); live = false }
    }
    onPlayerChanged: {
        live = false
        if (noLength) liveDelay.restart()
    }
    Timer { id: liveDelay; interval: 2000; onTriggered: root.live = root.noLength }
    readonly property string timeLabel: live ? "LIVE" : fmt(player?.position ?? 0)

    // nothing to show -> no widget, and the panel closes if it was open
    visible: hasPlayer
    onHasPlayerChanged: if (!hasPlayer) popup.open = false

    implicitWidth: pill.width
    implicitHeight: pill.height

    // MPRIS doesn't push the position, so ask for it: every second for the bar's clock,
    // twice a second while the panel is open
    Timer {
        running: root.playing
        interval: popup.open ? 500 : 1000
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // ── Small pieces ────────────────────────────────────────

    // Decorative equalizer: a few rounded bars that dance while `active`
    component Bars: Item {
    id: bars
    property bool active: false
    property color color: Theme.pop
    property real maxH: 14
    readonly property int count: 4

    implicitWidth: count * 3 + (count - 1) * 3
    implicitHeight: maxH

    Repeater {
        model: bars.count
        delegate: Rectangle {
            required property int index
            x: index * 6
            width: 3
            radius: 1.5

            // cava value drives the height directly
            readonly property real lvl: root.cavaLevels[index] ?? 0
            height: 3 + (bars.maxH - 3) * lvl
            anchors.verticalCenter: parent.verticalCenter
            color: bars.color

            // smooth the 60 fps updates slightly
            Behavior on height {
                NumberAnimation { duration: 80 }
            }
        }
    }
}
    // Round cover with a thin ring; a note glyph when there is no art
    component Cover: Item {
        id: cv
        property real size: 20
        property string source: ""
        width: size
        height: size

        ClippingRectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.trough
            Image {
                id: img
                anchors.fill: parent
                source: cv.source
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(cv.size * 2, cv.size * 2)
                visible: status === Image.Ready
            }
            Text {
                anchors.centerIn: parent
                visible: img.status !== Image.Ready
                text: "\uf001"
                color: Theme.dim
                font { family: Theme.font; pixelSize: Math.round(cv.size * 0.42) }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border { width: 1; color: Qt.alpha(Theme.border, 0.6) }
        }
    }

    // Thin seek line: soft gradient fill, small handle that appears on hover
    component Seek: Item {
        id: sk
        property real value: 0
        signal moved(real v)
        readonly property real shown: Math.max(0, Math.min(1, value))
        readonly property bool hot: sa.containsMouse || sa.pressed
        implicitHeight: 18

        Rectangle {
            id: tr
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: Theme.trough

            Rectangle {
                width: sk.shown * parent.width
                height: parent.height
                radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.pop }
                    GradientStop { position: 1.0; color: Qt.lighter(Theme.pop, 1.14) }
                }
                // smooth glide between the 0.5 s position updates
                Behavior on width { enabled: !sa.pressed; NumberAnimation { duration: 480 } }
            }
        }
        Rectangle {
            width: 10
            height: 10
            radius: 5
            color: Theme.fg
            anchors.verticalCenter: parent.verticalCenter
            x: sk.shown * (sk.width - width)
            scale: sk.hot ? 1 : 0
            opacity: sk.hot ? 1 : 0
            Behavior on scale   { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack } }
            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
        }
        MouseArea {
            id: sa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function update(mouse) { sk.moved(Math.max(0, Math.min(1, mouse.x / sk.width))) }
            onPressed: mouse => update(mouse)
            onPositionChanged: mouse => { if (pressed) update(mouse) }
        }
    }

    component Ctl: Rectangle {
        id: ctl
        property string glyph
        property int size: 34
        property bool primary: false
        property real hot: cArea.containsMouse ? 1 : 0
        Behavior on hot { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        signal clicked()

        width: size
        height: size
        radius: size / 2
        opacity: enabled ? 1 : 0.35
        scale: cArea.pressed ? 0.92 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

        color: primary ? "transparent" : Qt.alpha(Theme.fg, 0.10 * hot)
        gradient: primary ? popGrad : null
        Gradient {
            id: popGrad
            GradientStop { position: 0.0; color: Qt.lighter(Theme.pop, 1.14 + 0.08 * ctl.hot) }
            GradientStop { position: 1.0; color: Qt.lighter(Theme.pop, 1.0 + 0.08 * ctl.hot) }
        }

        Text {
            anchors.centerIn: parent
            // the play triangle looks left-heavy, nudge it
            anchors.horizontalCenterOffset: ctl.glyph === "\uf04b" ? 1.5 : 0
            text: ctl.glyph
            color: ctl.primary ? Theme.bg : Qt.tint(Theme.muted, Qt.alpha(Theme.fg, ctl.hot))
            font { family: Theme.font; pixelSize: Math.round(ctl.size * 0.4) }
        }
        MouseArea {
            id: cArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ctl.clicked()
        }
    }

    component Chip: Rectangle {
        id: chip
        property string label
        property bool current: false
        property bool playingNow: false
        signal clicked()

        height: 24
        width: chipText.implicitWidth + 22
        radius: height / 2
        color: Qt.alpha(Theme.fg, chipArea.containsMouse ? 0.08 : 0.03)
        border { width: 1; color: current ? Qt.alpha(Theme.pop, 0.7) : Qt.alpha(Theme.border, 0.5) }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Text {
            id: chipText
            anchors.centerIn: parent
            text: (chip.playingNow ? "\uf04b  " : "") + chip.label
            color: chip.current ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
        }
        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // ── Bar pill ────────────────────────────────────────────
    // One horizontal layout: [cover] [bars] [0:51] [title]. On the vertical bar the whole
    // row is rotated as a unit (the cover is turned back so the art stays upright).
    Rectangle {
        id: pill
        anchors.centerIn: parent
        readonly property real along: content.implicitWidth + 18     // length of the pill
        readonly property real across: root.vertical ? 28 : 26       // thickness of the pill
        width: root.vertical ? across : along
        height: root.vertical ? along : across
        radius: Math.min(width, height) / 2
        color: Qt.alpha(Theme.fg, (area.containsMouse || popup.open) ? 0.10 : 0.05)
        border { width: 1; color: Qt.alpha(Theme.border, (area.containsMouse || popup.open) ? 0.8 : 0.45) }
        scale: area.pressed ? 0.96 : 1
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

        TextMetrics {
            id: timeMetrics
            font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
            text: "00:00"
        }

        Row {
            id: content
            anchors.centerIn: parent
            spacing: 8
            rotation: root.vertical ? root.verticalTextAngle : 0

            Cover {
                size: 20
                anchors.verticalCenter: parent.verticalCenter
                rotation: root.vertical ? -root.verticalTextAngle : 0
                source: root.player?.trackArtUrl ?? ""
            }
            Bars { active: root.playing; maxH: 14; anchors.verticalCenter: parent.verticalCenter }
            Row {
                // the elapsed time is hidden on the vertical bar, but LIVE stays visible there
                visible: !root.vertical || root.live
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                // red dot beside LIVE, pulsing while the stream plays
                Rectangle {
                    visible: root.live
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.warn
                    property real phase: 1
                    opacity: root.playing ? phase : 0.45
                    SequentialAnimation on phase {
                        running: root.live && root.playing
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 800; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 800; easing.type: Easing.InOutSine }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.live ? implicitWidth : Math.max(timeMetrics.advanceWidth, implicitWidth)   // steady width
                    text: root.timeLabel
                    color: root.playing ? Theme.fg : Theme.muted
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                }
            }
            Text {
                visible: root.showTitle
                anchors.verticalCenter: parent.verticalCenter
                text: root.shortText
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (root.player?.canTogglePlaying) root.player.togglePlaying()
            } else {
                popup.open = !popup.open
            }
        }
    }

    // ── Panel ───────────────────────────────────────────────
    // Click outside or Esc closes it (SlidePopup handles that).
    SlidePopup {
        id: popup
        anchorItem: root
        barWindow: root.QsWindow.window
        // Keep the bar on screen while this popup is open (auto-hide)
        onOpenChanged: BarVisibility.holdCount += open ? 1 : -1
        Component.onDestruction: if (open) BarVisibility.holdCount -= 1
        contentWidth: 320
        contentHeight: col.implicitHeight + 2 * padding

        Column {
            id: col
            anchors.fill: parent
            spacing: 16

            // Cover + text
            Row {
                width: parent.width
                spacing: 16

                Cover { size: 76; source: root.player?.trackArtUrl ?? "" }

                Column {
                    width: parent.width - 76 - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Text {
                        width: parent.width
                        text: root.title
                        color: Theme.fg
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font { family: Theme.font; pixelSize: Theme.fontSize + 1; bold: true }
                    }
                    Text {
                        visible: text !== ""
                        width: parent.width
                        text: root.artist
                        elide: Text.ElideRight
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                    }
                    Row {
                        spacing: 8
                        topPadding: 3
                        Bars { active: root.playing; maxH: 11; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            visible: text !== ""
                            text: root.player?.identity ?? ""
                            color: Theme.dim
                            font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                        }
                    }
                }
            }

            // Seek line with the times under it (hidden for live streams: the pill says LIVE)
            Column {
                visible: (root.player?.lengthSupported ?? false) && !root.live
                width: parent.width
                spacing: 4

                Seek {
                    visible: !root.live
                    width: parent.width
                    enabled: root.canSeek
                    opacity: enabled ? 1 : 0.5
                    value: (root.player && root.player.length > 0) ? root.player.position / root.player.length : 0
                    onMoved: v => { if (root.canSeek) root.player.position = v * root.player.length }
                }

                Item {
                    width: parent.width
                    height: posText.implicitHeight

                    Text {
                        id: posText
                        visible: !root.live
                        anchors.left: parent.left
                        text: root.fmt(root.player?.position ?? 0)
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                    }
                    Text {
                        visible: !root.live
                        anchors.right: parent.right
                        text: root.fmt(root.player?.length ?? 0)
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                    }
                }
            }

            // Controls
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16

                Ctl {
                    glyph: "\uf048"
                    enabled: root.player?.canGoPrevious ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.player.previous()
                }
                Ctl {
                    glyph: root.playing ? "\uf04c" : "\uf04b"
                    size: 46
                    primary: true
                    enabled: root.player?.canTogglePlaying ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.player.togglePlaying()
                }
                Ctl {
                    glyph: "\uf051"
                    enabled: root.player?.canGoNext ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.player.next()
                }
            }

            // Player switcher, only when more than one player is active
            Flow {
                visible: root.shownPlayers.length > 1
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.shownPlayers
                    delegate: Chip {
                        required property var modelData
                        label: modelData.identity
                        current: modelData === root.player
                        playingNow: modelData.isPlaying
                        onClicked: root.pinnedPlayer = modelData
                    }
                }
            }
        }
    }
}
