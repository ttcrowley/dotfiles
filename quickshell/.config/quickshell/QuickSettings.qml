import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick

// Quick-settings button for the bar. Opens a panel with:
//   - output volume + output device picker (switch between speakers / headphones / EasyEffects)
//   - microphone volume
//   - tiles: Do Not Disturb, Dark mode, Night light, Keep awake, Vertical bar, Pin bar
//   - a mixer with one slider per app that is playing sound
//   - Restart shell / Open config (these used to live in the gear menu, ConfigMenu.qml)
// Click outside or press Esc to close (handled by SlidePopup).
Item {
    id: root
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    // The panel itself is the shared SlidePopup; `open` is its open state
    property alias open: popup.open
    property bool devicesOpen: false

    // Auto-hide: keep the bar on screen while the panel is open
    onOpenChanged: {
        BarVisibility.holdCount += open ? 1 : -1
        if (!open) devicesOpen = false
    }
    Component.onDestruction: if (open) BarVisibility.holdCount -= 1

    // The panel has its own sliders: keep the volume OSD quiet while it is open
    Binding { target: OsdState; property: "barVolumeActive"; value: true; when: root.open }

    // Where your Quickshell files live (opened in Yazi by "Open config").
    property string configDir: Quickshell.env("HOME") + "/.config/quickshell"

    // Kills every running instance (including stale ones), then starts a clean pair: the bar
    // and the dock. setsid keeps it alive after Quickshell kills itself. If you start the
    // shell with extra flags (-c name, -p path), put them on the `qs -d` parts.
    property var restartCommand: [
        "setsid", "-f", "sh", "-c",
        "pkill -x qs; pkill -x quickshell; sleep 0.5; qs -d; qs -p ~/.config/quickshell/dock -d"
    ]

    // ── Placement ───────────────────────────────────────────
    readonly property bool vertical: BarState.vertical

    // ── Audio ───────────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink      // current output (device picker)
    readonly property var volSink: AudioOut.target             // what the main volume slider drives
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values

    // Output devices: real and virtual sinks (EasyEffects shows up here too)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream && n.audio)
    // App streams that exist; the ones that actually play sound are picked once they are bound
    readonly property var streamCandidates: nodes.filter(n => n.isStream && n.audio)
    readonly property var streams: streamCandidates.filter(n => n.ready && isPlayback(n))

    // One slider per app: streams are grouped by application name (Zen opens one stream per
    // tab, games open several), and the group's slider drives all of them.
    function appKey(n) {
        const p = n.properties ?? {}
        return p["application.name"] || p["application.process.binary"] || n.name
    }
    // Only the keys go into the model (strings diff by value), so rows survive stream churn
    readonly property var appKeys: {
        const keys = []
        for (const n of streams) {
            const k = appKey(n)
            if (keys.indexOf(k) < 0) keys.push(k)
        }
        return keys
    }

    function isPlayback(n) {
        const mc = n.properties ? n.properties["media.class"] : undefined
        return mc ? mc === "Stream/Output/Audio" : !n.isSink
    }
    function appName(n) {
        const p = n.properties ?? {}
        return p["application.name"] || p["media.name"] || n.nickname || n.name
    }
    function deviceName(n) {
        return n ? (n.description || n.nickname || n.name) : "No output"
    }
    function speakerGlyph(muted, vol) {
        return muted ? "\uf026" : (vol < 0.5 ? "\uf027" : "\uf028")
    }

    // Bound nodes have their volume / properties populated
    PwObjectTracker {
        objects: root.sinks.concat(root.streamCandidates, [root.sink, root.volSink, root.source])
    }

    // ── Bar button ──────────────────────────────────────────
    Text {
        id: icon
        text: "\uf1de"
        color: iconArea.containsMouse || root.open ? Theme.fg : Theme.dim
        font { family: Theme.font; pixelSize: Theme.fontSize + 1 }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    MouseArea {
        id: iconArea
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open = !root.open
    }

    // Faint line that fades out toward both ends
    component Divider: Rectangle {
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0;  color: Qt.alpha(Theme.border, 0) }
            GradientStop { position: 0.2;  color: Qt.alpha(Theme.border, 0.7) }
            GradientStop { position: 0.8;  color: Qt.alpha(Theme.border, 0.7) }
            GradientStop { position: 1.0;  color: Qt.alpha(Theme.border, 0) }
        }
    }

    // ── A tile (toggle) ─────────────────────────────────────
    component Tile: Item {
        id: tile
        property string glyph
        property string title
        property string status
        property bool active: false
        property bool dimmed: false
        signal clicked()

        // 0..1, eased
        property real hot: (tArea.containsMouse && !dimmed) ? 1 : 0
        property real amt: active ? 1 : 0
        Behavior on hot { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
        Behavior on amt { NumberAnimation { duration: Theme.animMed;  easing.type: Easing.OutCubic } }

        height: 54
        opacity: dimmed ? 0.5 : 1
        scale: (tArea.pressed && !dimmed) ? 0.96 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

        // Inactive: a whisper of the text color. Active: the inverted pill, like the tray
        // (Theme.fg is light in the dark theme and dark in the light theme, the opposite of
        // the panel), with Theme.bg for the icon and text on top of it.
        Rectangle {
            anchors.fill: parent
            radius: 14
            border {
                width: 1
                color: Qt.alpha(Qt.tint(Theme.border, Qt.alpha(Theme.fg, tile.amt)), 0.35 + 0.65 * tile.amt + 0.2 * tile.hot * (1 - tile.amt))
            }
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.alpha(Theme.fg, (0.05 + 0.04 * tile.hot) * (1 - tile.amt) + tile.amt)
                }
                GradientStop {
                    position: 1.0
                    // a touch toward the background at the bottom: a soft monochrome gradient
                    color: Qt.alpha(Qt.tint(Theme.fg, Qt.alpha(Theme.bg, 0.14 * tile.amt)),
                                    (0.02 + 0.03 * tile.hot) * (1 - tile.amt) + tile.amt)
                }
            }
        }

        Text {
            id: tg
            width: 22
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: tile.glyph
            color: Qt.tint(Qt.tint(Theme.dim, Qt.alpha(Theme.fg, tile.hot)), Qt.alpha(Theme.bg, tile.amt))
            font { family: Theme.font; pixelSize: Theme.fontSize + 2 }
        }
        Column {
            anchors.left: tg.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                width: parent.width
                text: tile.title
                elide: Text.ElideRight
                color: Qt.tint(Theme.fg, Qt.alpha(Theme.bg, tile.amt))
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
            Text {
                width: parent.width
                text: tile.status
                elide: Text.ElideRight
                color: Qt.tint(Theme.muted, Qt.alpha(Theme.bg, 0.8 * tile.amt))
                font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
            }
        }
        MouseArea {
            id: tArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: tile.dimmed ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: if (!tile.dimmed) tile.clicked()
        }
    }

    // ── Panel ───────────────────────────────────────────────
    SlidePopup {
        id: popup
        anchorItem: root
        barWindow: root.QsWindow.window
        contentWidth: 340
        contentHeight: col.implicitHeight + 2 * padding
        padding: 16

            Column {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top }
                spacing: 12

                // Output volume
                VolumeRow {
                    width: parent.width
                    icon: root.speakerGlyph(muted, value)
                    value: root.volSink?.audio?.volume ?? 0
                    muted: root.volSink?.audio?.muted ?? false
                    onToggleMute: if (root.volSink?.audio) root.volSink.audio.muted = !root.volSink.audio.muted
                    onMoved: v => { if (root.volSink?.audio) root.volSink.audio.volume = v }
                }

                // Output device: current one, click to pick another
                Rectangle {
                    width: parent.width
                    height: 32
                    radius: 12
                    color: Qt.alpha(Theme.fg, devArea.containsMouse ? 0.08 : 0.04)
                    border { width: 1; color: root.devicesOpen ? Theme.dim : Qt.alpha(Theme.border, 0.5) }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: 12
                            right: chevron.left
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        text: root.deviceName(root.sink)
                        elide: Text.ElideRight
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                    }
                    Text {
                        id: chevron
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.devicesOpen ? "\uf106" : "\uf107"
                        color: Theme.dim
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                    MouseArea {
                        id: devArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.devicesOpen = !root.devicesOpen
                    }
                }

                Item {
                    id: devList
                    width: parent.width
                    height: root.devicesOpen ? devCol.implicitHeight : 0
                    visible: height > 0.5
                    opacity: root.devicesOpen ? 1 : 0
                    clip: true
                    Behavior on height  { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                Column {
                    id: devCol
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: root.sinks
                        delegate: Rectangle {
                            id: devRow
                            required property var modelData
                            readonly property bool current: modelData.id === root.sink?.id

                            width: parent.width
                            height: 30
                            radius: 10
                            color: Qt.alpha(Theme.fg, rowArea.containsMouse ? 0.08 : 0)
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            Text {
                                id: dot
                                width: 18
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: devRow.current ? "\uf111" : ""
                                color: Theme.fg
                                font { family: Theme.font; pixelSize: Theme.fontSize - 5 }
                            }
                            Text {
                                anchors {
                                    left: dot.right
                                    leftMargin: 6
                                    right: parent.right
                                    rightMargin: 10
                                    verticalCenter: parent.verticalCenter
                                }
                                text: root.deviceName(devRow.modelData)
                                elide: Text.ElideRight
                                color: devRow.current ? Theme.fg : Theme.muted
                                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                            }
                            MouseArea {
                                id: rowArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Pipewire.preferredDefaultAudioSink = devRow.modelData
                                    root.devicesOpen = false
                                }
                            }
                        }
                    }
                }
                }

                // Microphone
                VolumeRow {
                    visible: !!(root.source && root.source.audio)
                    width: parent.width
                    icon: muted ? "\uf131" : "\uf130"
                    value: root.source?.audio?.volume ?? 0
                    muted: root.source?.audio?.muted ?? false
                    onToggleMute: if (root.source?.audio) root.source.audio.muted = !root.source.audio.muted
                    onMoved: v => { if (root.source?.audio) root.source.audio.volume = v }
                }

                // Divider
                Divider { width: parent.width }

                // Tiles
                Grid {
                    id: tiles
                    width: parent.width
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8
                    readonly property real cell: (width - columnSpacing) / 2

                    Tile {
                        width: tiles.cell
                        glyph: NotifState.manualDnd ? "\uf1f6" : "\uf0f3"
                        title: "Do not disturb"
                        status: NotifState.manualDnd ? "On"
                              : NotifState.dnd ? "Focus session" : "Off"
                        active: NotifState.manualDnd
                        onClicked: NotifState.manualDnd = !NotifState.manualDnd
                    }
                    Tile {
                        width: tiles.cell
                        glyph: Theme.dark ? "\uf186" : "\uf185"
                        title: "Dark mode"
                        status: Theme.dark ? "Dark" : "Light"
                        active: Theme.dark
                        onClicked: Theme.toggle()
                    }
                    Tile {
                        width: tiles.cell
                        glyph: "\uf042"
                        title: "Night light"
                        status: !QuickSettingsState.nightAvailable ? "hyprsunset not installed"
                              : QuickSettingsState.nightLight ? QuickSettingsState.nightTemperature + " K"
                              : "Off"
                        active: QuickSettingsState.nightLight
                        dimmed: !QuickSettingsState.nightAvailable
                        onClicked: QuickSettingsState.nightLight = !QuickSettingsState.nightLight
                    }
                    Tile {
                        width: tiles.cell
                        glyph: "\uf0f4"
                        title: "Keep awake"
                        status: QuickSettingsState.keepAwake ? "On" : "Off"
                        active: QuickSettingsState.keepAwake
                        onClicked: QuickSettingsState.keepAwake = !QuickSettingsState.keepAwake
                    }
                    Tile {
                        width: tiles.cell
                        glyph: BarState.vertical ? "\uf07e" : "\uf07d"
                        title: "Vertical bar"
                        status: BarState.vertical ? "On" : "Off"
                        active: BarState.vertical
                        // the bar changes shape under the panel, so close it after switching
                        onClicked: { BarState.toggle(); root.open = false }
                    }
                    Tile {
                        width: tiles.cell
                        glyph: "\uf08d"
                        title: "Pin bar"
                        status: BarVisibility.pinned ? "Always visible" : "Auto-hide"
                        active: BarVisibility.pinned
                        onClicked: BarVisibility.toggle()
                    }
                }

                // Mixer: one row per app that is playing sound
                Column {
                    visible: root.appKeys.length > 0
                    width: parent.width
                    spacing: 8

                    Divider { width: parent.width }
                    Text {
                        text: "Apps"
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                    }

                    Repeater {
                        model: ScriptModel { values: root.appKeys.slice(0, 6) }
                        delegate: VolumeRow {
                            id: appRow
                            required property var modelData
                            // every stream of this app (all tabs / instances)
                            readonly property var nodes: root.streams.filter(n => root.appKey(n) === modelData)

                            width: parent.width
                            labelWidth: 96
                            label: nodes.length ? root.appName(nodes[0]) : modelData
                            icon: root.speakerGlyph(muted, value)
                            // shows the loudest stream; dragging sets them all to the same level
                            value: nodes.length ? Math.max(...nodes.map(n => n.audio.volume)) : 0
                            muted: nodes.length > 0 && nodes.every(n => n.audio.muted)
                            onToggleMute: { const m = !muted; nodes.forEach(n => n.audio.muted = m) }
                            onMoved: v => nodes.forEach(n => n.audio.volume = v)
                        }
                    }
                }

                // Shell actions
                Divider { width: parent.width }
                Row {
                    width: parent.width
                    spacing: 8
                    ActionButton {
                        width: (parent.width - parent.spacing) / 2
                        glyph: "\uf01e"
                        label: "Restart shell"
                        onClicked: {
                            root.open = false
                            Quickshell.execDetached(root.restartCommand)
                        }
                    }
                    ActionButton {
                        width: (parent.width - parent.spacing) / 2
                        glyph: "\uf07b"
                        label: "Open config"
                        onClicked: {
                            root.open = false
                            Quickshell.execDetached(["kitty", "yazi", root.configDir])
                        }
                    }
                }
            }
    }
}
