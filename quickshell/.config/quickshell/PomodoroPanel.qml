import QtQuick

// The card that slides out of the bar: ring, current task, Focus / Pause / Resume,
// and the retractable tasks submenu.
Rectangle {
    id: root

    // Fixed top part (ring + buttons) and the retractable submenu below it.
    // The popup window is sized for `expandedH`; the card itself animates between the two.
    readonly property int mainH: 290
    readonly property int collapsedH: mainH + menu.headerHeight
    readonly property int expandedH: collapsedH + menu.maxBodyHeight
    property alias submenuOpen: menu.expanded
    property bool watching: false      // popup is open (the clipboard is only checked then)

    implicitWidth: 232
    implicitHeight: mainH + menu.implicitHeight
    clip: true
    radius: Theme.radius
    color: Theme.bg
    border { width: 1; color: Theme.border }

    readonly property string mode: PomodoroService.mode   // idle | running | paused
    readonly property bool paused: mode === "paused"

    readonly property var snappy: [0.2, 0, 0, 1, 1, 1]

    component PillButton: Rectangle {
        id: btn
        property string text: ""
        property string icon: ""
        property bool primary: true
        signal clicked()

        height: 40
        width: text === "" ? height : content.implicitWidth + 36
        radius: height / 2

        color: primary ? (area.containsMouse ? Theme.fg : Theme.accent)
                       : (area.containsMouse ? Theme.border : Theme.surface)
        scale: area.pressed ? 0.96 : 1

        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        Behavior on width {
            NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
        }

        Row {
            id: content
            anchors.centerIn: parent
            spacing: btn.text === "" ? 0 : 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.icon
                color: btn.primary ? Theme.bg : Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: btn.text !== ""
                text: btn.text
                color: btn.primary ? Theme.bg : Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize; bold: true }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    PomodoroRing {
            x: (root.width - width) / 2
            y: 20
            width: 176
            height: 176
            value: PomodoroService.fractionLeft
            label: PomodoroService.timeText
            caption: PomodoroService.phaseLabel
            running: PomodoroService.running
            fillColor: PomodoroService.phase === "focus" ? Theme.accent : Theme.green
            trackColor: Theme.surface
            textColor: Theme.fg
            fontFamily: Theme.font
        }

    // Current task (space is always reserved so nothing jumps)
    Item {
        id: currentTaskLine
        x: 20
        y: 204
        width: root.width - 40
        height: 18
        readonly property int idx: PomodoroService.currentTask
        opacity: idx >= 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMed } }

        Row {
            anchors.centerIn: parent
            spacing: 5

            Text {
                id: ctLabel
                text: "Current task:"
                color: Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
            }
            Text {
                width: Math.min(implicitWidth, currentTaskLine.width - ctLabel.implicitWidth - 5)
                elide: Text.ElideRight
                text: currentTaskLine.idx >= 0 ? PomodoroService.tasks[currentTaskLine.idx].text : ""
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize - 3; bold: true }
            }
        }
    }

    Row {
            x: (root.width - width) / 2
            y: 234
            spacing: 0

            PillButton {
                text: root.mode === "idle" ? (PomodoroService.phase === "focus" ? "Focus" : "Break")
                      : root.mode === "running" ? "Pause" : "Resume"
                icon: root.mode === "running" ? "\uf04c" : "\uf04b"
                primary: root.mode !== "running"
                onClicked: {
                    if (root.mode === "running") PomodoroService.pause()
                    else if (root.mode === "paused") PomodoroService.resume()
                    else PomodoroService.start()
                }
            }

            // Reset only shows up while paused
            Item {
                height: 40
                width: root.paused ? 50 : 0
                opacity: root.paused ? 1 : 0
                clip: true
                enabled: root.paused

                Behavior on width {
                    NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                }
                Behavior on opacity { NumberAnimation { duration: Theme.animMed } }

                PillButton {
                    x: 10
                    icon: "\uf0e2"
                    primary: false
                    onClicked: PomodoroService.reset()
                }
            }

            // Skip to the next phase (while a session is going, or during a break)
            Item {
                readonly property bool shown: root.mode !== "idle" || PomodoroService.phase !== "focus"
                height: 40
                width: shown ? 50 : 0
                opacity: shown ? 1 : 0
                clip: true
                enabled: shown

                Behavior on width {
                    NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: root.snappy }
                }
                Behavior on opacity { NumberAnimation { duration: Theme.animMed } }

                PillButton {
                    x: 10
                    icon: "\uf051"
                    primary: false
                    onClicked: PomodoroService.skip()
                }
            }
        }

    PomodoroSubmenu {
        id: menu
        y: root.mainH
        width: parent.width
        title: "Session"
        badge: PomodoroService.tasks.length > 0
               ? PomodoroService.tasksDone + "/" + PomodoroService.tasks.length : ""
        bodyHeight: content.implicitHeight + 24        // 10 top + 14 bottom padding
        // 3 task rows + add button, divider, 3 duration rows, divider, music row + error line
        maxBodyHeight: 328

        Column {
            id: content
            x: 20
            y: 10
            width: parent.width - 40

            PomodoroTasks {
                width: parent.width
                maxListHeight: 100
                onAddRequested: editor.show(-1)
                onEditRequested: i => editor.show(i)
            }

            Item {
                width: parent.width
                height: 13
                Rectangle { y: 6; width: parent.width; height: 1; color: Theme.surface }
            }

            PomodoroDuration {
                width: parent.width
                label: "Focus"
                value: PomodoroService.focusMin
                step: 5
                from: 5
                to: 120
                locked: PomodoroService.mode !== "idle"
                onAdjust: delta => PomodoroService.setDuration("focus", PomodoroService.focusMin + delta)
            }
            PomodoroDuration {
                width: parent.width
                label: "Short break"
                value: PomodoroService.shortBreakMin
                step: 1
                from: 1
                to: 60
                locked: PomodoroService.mode !== "idle"
                onAdjust: delta => PomodoroService.setDuration("short", PomodoroService.shortBreakMin + delta)
            }
            PomodoroDuration {
                width: parent.width
                label: "Long break"
                value: PomodoroService.longBreakMin
                step: 1
                from: 1
                to: 60
                locked: PomodoroService.mode !== "idle"
                onAdjust: delta => PomodoroService.setDuration("long", PomodoroService.longBreakMin + delta)
            }

            Item {
                width: parent.width
                height: 13
                Rectangle { y: 6; width: parent.width; height: 1; color: Theme.surface }
            }

            PomodoroMusic {
                width: parent.width
                active: root.watching && menu.expanded
            }
        }
    }

    PomodoroTaskEditor {
        id: editor
        anchors.fill: parent
        z: 10
    }
}
