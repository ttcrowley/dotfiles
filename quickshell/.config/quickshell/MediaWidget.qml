import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Widgets
import QtQuick

// Now playing (MPRIS). Sits left of the clock; only visible while a player is playing or paused.
//   left click   -> panel slides out of the bar: cover, title, seek bar, prev / play / next
//   middle click -> play / pause
// Works with anything that speaks MPRIS: Zen (YouTube, Spotify web...), Spotify, mpv with the
// mpv-mpris plugin, and so on. If several players are active the panel shows one chip each.
Item {
    id: root

    readonly property bool vertical: BarState.vertical
    readonly property real maxTextWidth: 220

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

    readonly property bool canSeek:
        !!player && player.canSeek && player.positionSupported && player.lengthSupported

    function fmt(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const r = s % 60
        return Math.floor(s / 60) + ":" + (r < 10 ? "0" : "") + r
    }

    // nothing to show -> no widget, and the panel closes if it was open
    visible: hasPlayer
    onHasPlayerChanged: if (!hasPlayer) popup.open = false

    implicitWidth: row.implicitWidth
    implicitHeight: vertical ? row.implicitHeight : 24

    // ── Bar button ──────────────────────────────────────────
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.playing ? "\uf001" : "\uf04c"    // note while playing, pause while paused
            color: popup.open || area.containsMouse ? Theme.fg
                 : root.playing ? Theme.pop : Theme.dim
            font { family: Theme.font; pixelSize: Theme.fontSize + 1 }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }
        Text {
            visible: !root.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: root.barText
            width: Math.min(implicitWidth, root.maxTextWidth)
            elide: Text.ElideRight
            color: popup.open || area.containsMouse || root.playing ? Theme.fg : Theme.dim
            font { family: Theme.font; pixelSize: Theme.fontSize }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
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

    // MPRIS doesn't push the position, so ask for it twice a second while the panel is open
    Timer {
        running: popup.open && root.playing
        interval: 500
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // ── Small controls used by the panel ────────────────────
    component Ctl: Rectangle {
        id: ctl
        property string glyph
        property int size: 34
        property bool primary: false
        signal clicked()

        width: size
        height: size
        radius: size / 2
        opacity: enabled ? 1 : 0.35
        color: primary ? (cArea.containsMouse ? Qt.lighter(Theme.pop, 1.1) : Theme.pop)
             : (cArea.containsMouse ? Theme.border : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Text {
            anchors.centerIn: parent
            // the play triangle looks left-heavy, nudge it
            anchors.horizontalCenterOffset: ctl.glyph === "\uf04b" ? 1.5 : 0
            text: ctl.glyph
            color: ctl.primary ? Theme.bg : Theme.fg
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
        color: chipArea.containsMouse ? Theme.border : "transparent"
        border { width: 1; color: current ? Theme.pop : Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Text {
            id: chipText
            anchors.centerIn: parent
            text: (chip.playingNow ? "\uf04b  " : "") + chip.label
            color: chip.current ? Theme.pop : Theme.muted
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

    // ── Panel ───────────────────────────────────────────────
    // Click outside closes it (the bar window is included so the button click doesn't close-then-reopen)
    HyprlandFocusGrab {
        windows: [popup, root.QsWindow.window]
        active: popup.open
        onCleared: popup.open = false
    }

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
            spacing: 14

            // Cover + text
            Row {
                width: parent.width
                spacing: 14

                ClippingRectangle {
                    width: 88
                    height: 88
                    radius: 10
                    color: Theme.surface

                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(176, 176)
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: art.status !== Image.Ready
                        text: "\uf001"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: 30 }
                    }
                }

                Column {
                    width: parent.width - 88 - parent.spacing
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
                    Text {
                        visible: text !== ""
                        width: parent.width
                        text: root.player?.trackAlbum ?? ""
                        elide: Text.ElideRight
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                    }
                    Text {
                        visible: text !== ""
                        width: parent.width
                        text: root.player?.identity ?? ""
                        elide: Text.ElideRight
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                    }
                }
            }

            // Seek bar (hidden for live streams that have no length)
            Item {
                visible: root.player?.lengthSupported ?? false
                width: parent.width
                height: 18

                Text {
                    id: posText
                    width: 38
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.fmt(root.player?.position ?? 0)
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                }
                PanelSlider {
                    anchors {
                        left: posText.right
                        right: lenText.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 6
                        rightMargin: 6
                    }
                    enabled: root.canSeek
                    opacity: enabled ? 1 : 0.5
                    value: (root.player && root.player.length > 0) ? root.player.position / root.player.length : 0
                    onMoved: v => { if (root.canSeek) root.player.position = v * root.player.length }
                }
                Text {
                    id: lenText
                    width: 38
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: root.fmt(root.player?.length ?? 0)
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                }
            }

            // Controls
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14

                Ctl {
                    glyph: "\uf048"
                    enabled: root.player?.canGoPrevious ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.player.previous()
                }
                Ctl {
                    glyph: root.playing ? "\uf04c" : "\uf04b"
                    size: 44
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
