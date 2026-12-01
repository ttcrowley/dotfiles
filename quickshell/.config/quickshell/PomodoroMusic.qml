import QtQuick

// Focus music, in one slim row that changes with what's going on:
//   • a YouTube link is in the clipboard (and none is set)  ->  "+ Add copied link"
//   • a link is set                                         ->  mini player: play/pause + volume
//   • otherwise (or after clicking the pencil)              ->  link field
// The song only plays while a focus session runs.
Column {
    id: root
    spacing: 8

    // True while the submenu is open: the clipboard is only polled then
    property bool active: false
    property bool editing: false     // pencil clicked: show the field even with a link set

    readonly property bool hasLink: PomodoroService.link !== ""
    readonly property string mode: editing ? "field"
                                 : hasLink ? "player"
                                 : PomodoroService.clipLink !== "" ? "plus"
                                 : "field"
    readonly property string error: PomodoroService.linkError !== ""
                                    ? PomodoroService.linkError : PomodoroService.musicError

    onModeChanged: if (mode === "field" && editing) Qt.callLater(() => input.forceActiveFocus())

    Timer {
        interval: 1000
        repeat: true
        running: root.active && !root.hasLink
        triggeredOnStart: true
        onTriggered: PomodoroService.pollClipboard()
    }

    Connections {
        target: PomodoroService
        function onLinkChanged() {
            input.text = PomodoroService.link
            root.editing = false
        }
    }

    // All three layouts share one 36px slot and crossfade
    Item {
        width: parent.width
        height: 36

        // ── + Add copied link ───────────────────────────────
        Item {
            anchors.fill: parent
            opacity: root.mode === "plus" ? 1 : 0
            visible: opacity > 0.01
            enabled: root.mode === "plus"
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Rectangle {
                anchors.left: parent.left
                anchors.right: editPlus.left
                anchors.rightMargin: 8
                height: parent.height
                radius: 8
                color: plusArea.containsMouse ? Theme.fg : Theme.pop
                scale: plusArea.pressed ? 0.98 : 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: "\uf067  Add copied link"
                    color: Theme.bg
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2; bold: true }
                }
                MouseArea {
                    id: plusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: PomodoroService.addClipboardLink()
                }
            }

            Rectangle {
                id: editPlus
                anchors.right: parent.right
                width: 36
                height: parent.height
                radius: 8
                color: "transparent"
                border { color: editPlusArea.containsMouse ? Theme.muted : Theme.border; width: 1 }
                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    anchors.centerIn: parent
                    text: "\uf040"
                    color: editPlusArea.containsMouse ? Theme.fg : Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                }
                MouseArea {
                    id: editPlusArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.editing = true
                }
            }
        }

        // ── Mini player ─────────────────────────────────────
        Item {
            anchors.fill: parent
            opacity: root.mode === "player" ? 1 : 0
            visible: opacity > 0.01
            enabled: root.mode === "player"
            Behavior on opacity { NumberAnimation { duration: 180 } }

            // Play / pause (the music switch: pause = no song during focus)
            Rectangle {
                id: playBtn
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 17
                color: playArea.containsMouse ? Theme.border : Theme.surface
                border { color: PomodoroService.playing ? Theme.pop : "transparent"; width: 1 }
                scale: playArea.pressed ? 0.94 : 1
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: PomodoroService.musicOn ? 0 : 1
                    text: PomodoroService.musicOn ? "\uf04c" : "\uf04b"
                    color: PomodoroService.musicOn ? Theme.pop : Theme.muted
                    font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
                }
                MouseArea {
                    id: playArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: PomodoroService.setMusicOn(!PomodoroService.musicOn)
                }
            }

            // Volume
            Item {
                id: volRow
                anchors.left: playBtn.right
                anchors.leftMargin: 10
                anchors.right: editBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 22

                readonly property int vol: PomodoroService.musicVolume

                // Click the icon to mute / unmute
                Text {
                    id: volIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    text: PomodoroService.musicMuted || volRow.vol === 0 ? "\uf026"
                        : volRow.vol < 50 ? "\uf027" : "\uf028"
                    color: PomodoroService.musicMuted ? Theme.warn
                         : muteArea.containsMouse ? Theme.fg : Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    MouseArea {
                        id: muteArea
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroService.setMuted(!PomodoroService.musicMuted)
                    }
                }

                Item {
                    id: slider
                    anchors.left: volIcon.right
                    anchors.leftMargin: 4
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18

                    readonly property int handleSize: 12

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Theme.surface

                        Rectangle {
                            width: handle.x + handle.width / 2
                            height: parent.height
                            radius: 2
                            color: PomodoroService.musicMuted ? Theme.dim : Theme.pop
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        }
                    }

                    Rectangle {
                        id: handle
                        anchors.verticalCenter: parent.verticalCenter
                        width: slider.handleSize
                        height: slider.handleSize
                        radius: width / 2
                        x: volRow.vol / 100 * (slider.width - width)
                        color: Theme.fg
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function update(mouseX) {
                            const half = slider.handleSize / 2
                            PomodoroService.setVolume((mouseX - half) / (slider.width - slider.handleSize) * 100)
                        }

                        onPressed: mouse => update(mouse.x)
                        onPositionChanged: mouse => { if (pressed) update(mouse.x) }
                    }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => PomodoroService.setVolume(volRow.vol + (event.angleDelta.y > 0 ? 5 : -5))
                }
            }

            // Open the link field again
            Text {
                id: editBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                horizontalAlignment: Text.AlignHCenter
                text: "\uf040"
                color: editArea.containsMouse ? Theme.fg : Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                MouseArea {
                    id: editArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.editing = true
                }
            }
        }

        // ── Link field ──────────────────────────────────────
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Theme.surface
            opacity: root.mode === "field" ? 1 : 0
            visible: opacity > 0.01
            enabled: root.mode === "field"
            Behavior on opacity { NumberAnimation { duration: 180 } }
            border {
                color: root.error !== "" ? Theme.warn : input.activeFocus ? Theme.pop : Theme.border
                width: 1
            }

            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }

            Row {
                id: fieldButtons
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12

                // Cancel (only when there's a link to go back to)
                Text {
                    visible: root.hasLink
                    text: "\uf00d"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.editing = false; input.text = PomodoroService.link; input.focus = false }
                    }
                }
                // Paste from the clipboard
                Text {
                    text: "\uf0ea"
                    color: Theme.accent
                    font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroService.paste()
                    }
                }
            }

            TextInput {
                id: input
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: fieldButtons.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                selectByMouse: true
                color: Theme.fg
                selectionColor: Theme.accent
                selectedTextColor: Theme.bg
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                text: PomodoroService.link
                onActiveFocusChanged: if (activeFocus) selectAll()
                onAccepted: {
                    // Enter on an empty field removes the link
                    if (text.trim() === "" && root.hasLink) { PomodoroService.clearLink(); root.editing = false }
                    else if (PomodoroService.submitLink(text)) { root.editing = false; focus = false }
                }
                Keys.onEscapePressed: { root.editing = false; text = PomodoroService.link; focus = false }
            }

            Text {
                anchors.left: input.left
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length === 0
                text: "\uf001  YouTube link…"
                color: Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
            }
        }
    }

    // Link / mpv problems (the card grows by one line while there is one)
    Text {
        width: parent.width
        height: visible ? 14 : 0
        visible: root.error !== ""
        elide: Text.ElideRight
        text: root.error
        color: Theme.warn
        font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
    }
}
