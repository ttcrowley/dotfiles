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
// Same overlay pattern as PowerMenu: click outside or press Esc to close.
Item {
    id: root
    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    property bool open: false
    property bool devicesOpen: false

    // Auto-hide: keep the bar on screen while the panel is open
    onOpenChanged: {
        BarVisibility.holdCount += open ? 1 : -1
        if (open) Qt.callLater(() => keys.forceActiveFocus())
        else devicesOpen = false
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

    // ── Placement (same rules as PowerMenu) ─────────────────
    readonly property bool vertical: BarState.vertical
    readonly property int menuTop: (root.QsWindow.window?.height ?? 0) + 10
    readonly property int menuRight: 12
    readonly property int menuLeft: (root.QsWindow.window?.width ?? 0) + 6 + 10
    readonly property int menuBottom: 6

    // ── Audio ───────────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values

    // Output devices: real and virtual sinks (EasyEffects shows up here too)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream && n.audio)
    // App streams that exist; the ones that actually play sound are picked once they are bound
    readonly property var streamCandidates: nodes.filter(n => n.isStream && n.audio)
    readonly property var streams: streamCandidates.filter(n => n.ready && isPlayback(n))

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
        objects: root.sinks.concat(root.streamCandidates, [root.sink, root.source])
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

    // ── A tile (toggle) ─────────────────────────────────────
    component Tile: Rectangle {
        id: tile
        property string glyph
        property string title
        property string status
        property bool active: false
        property bool dimmed: false
        signal clicked()

        height: 52
        radius: Theme.radiusSmall
        opacity: dimmed ? 0.5 : 1
        color: active ? Qt.alpha(Theme.pop, 0.16)
             : (tArea.containsMouse && !dimmed ? Theme.border : "transparent")
        border { width: 1; color: active ? Theme.pop : Theme.border }
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Text {
            id: tg
            width: 22
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: tile.glyph
            color: tile.active ? Theme.pop : Theme.dim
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
                color: tile.active ? Theme.pop : Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            }
            Text {
                width: parent.width
                text: tile.status
                elide: Text.ElideRight
                color: Theme.muted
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
    PanelWindow {
        id: overlay
        visible: root.open
        screen: root.QsWindow.window?.screen ?? null
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Click outside closes
        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Item {
            id: keys
            focus: true
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) root.open = false
                event.accepted = true
            }
        }

        Rectangle {
            id: box
            x: root.vertical ? root.menuLeft : parent.width - width - root.menuRight
            y: root.vertical ? parent.height - height - root.menuBottom : root.menuTop
            width: 340
            height: col.implicitHeight + 32
            radius: Theme.radius
            color: Theme.surface
            border { color: Theme.border; width: 1 }

            // Swallows clicks on the gaps
            MouseArea { anchors.fill: parent }

            Column {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                spacing: 12

                // Output volume
                VolumeRow {
                    width: parent.width
                    icon: root.speakerGlyph(muted, value)
                    value: root.sink?.audio?.volume ?? 0
                    muted: root.sink?.audio?.muted ?? false
                    onToggleMute: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
                    onMoved: v => { if (root.sink?.audio) root.sink.audio.volume = v }
                }

                // Output device: current one, click to pick another
                Rectangle {
                    width: parent.width
                    height: 32
                    radius: Theme.radiusSmall
                    color: devArea.containsMouse ? Theme.border : "transparent"
                    border { width: 1; color: root.devicesOpen ? Theme.dim : Theme.border }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: 10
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

                Column {
                    visible: root.devicesOpen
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
                            radius: Theme.radiusSmall
                            color: rowArea.containsMouse ? Theme.border : "transparent"

                            Text {
                                id: dot
                                width: 18
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: devRow.current ? "\uf111" : ""
                                color: Theme.pop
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
                Rectangle { width: parent.width; height: 1; color: Theme.border }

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
                    visible: root.streams.length > 0
                    width: parent.width
                    spacing: 8

                    Rectangle { width: parent.width; height: 1; color: Theme.border }
                    Text {
                        text: "Apps"
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                    }

                    Repeater {
                        model: root.streams.slice(0, 6)
                        delegate: VolumeRow {
                            required property var modelData
                            width: parent.width
                            labelWidth: 96
                            label: root.appName(modelData)
                            icon: root.speakerGlyph(muted, value)
                            value: modelData.audio.volume
                            muted: modelData.audio.muted
                            onToggleMute: modelData.audio.muted = !modelData.audio.muted
                            onMoved: v => modelData.audio.volume = v
                        }
                    }
                }

                // Shell actions
                Rectangle { width: parent.width; height: 1; color: Theme.border }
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
}
