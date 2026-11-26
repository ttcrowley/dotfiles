import QtQuick

// New / edit task form. Covers the whole card while open (fades in over it).
Rectangle {
    id: root

    property bool open: false
    property int editIndex: -1          // -1 = new task

    property real t: open ? 1 : 0
    Behavior on t {
        NumberAnimation {
            duration: 240
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }

    function show(i: int): void {
        editIndex = i
        titleField.text = i >= 0 ? PomodoroService.tasks[i].text : ""
        countStepper.value = i >= 0 ? PomodoroService.tasks[i].target : 1
        open = true
        Qt.callLater(() => titleField.input.forceActiveFocus())
    }

    function save(): void {
        const title = titleField.text.trim()
        if (title === "") { titleField.input.forceActiveFocus(); return }
        if (editIndex >= 0) PomodoroService.updateTask(editIndex, title, countStepper.value)
        else PomodoroService.addTask(title, countStepper.value)
        open = false
    }

    visible: open || t > 0.001
    opacity: t
    enabled: open
    color: Theme.bg
    radius: Theme.radius

    MouseArea { anchors.fill: parent }   // swallow clicks so nothing underneath fires

    Column {
        x: 20
        y: 20
        width: parent.width - 40
        spacing: 16

        Item {
            width: parent.width
            height: 24

            Text {
                text: root.editIndex >= 0 ? "Edit Task" : "New Task"
                color: Theme.fg
                font { family: Theme.font; pixelSize: Theme.fontSize + 2; bold: true }
            }
            Text {
                anchors.right: parent.right
                text: "\uf00d"
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.fontSize + 2 }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.open = false
                }
            }
        }

        Column {
            width: parent.width
            spacing: 6

            Text {
                text: "Task title"
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.fontSize - 2; bold: true }
            }
            PomodoroField {
                id: titleField
                width: parent.width
                placeholder: "What are you working on?"
                onAccepted: root.save()
                onEscaped: root.open = false
            }
        }

        Column {
            width: parent.width
            spacing: 6

            Text {
                text: "Expected pomodoros"
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.fontSize - 2; bold: true }
            }
            Row {
                spacing: 14

                PomodoroStepper {
                    id: countStepper
                    onAccepted: root.save()
                    onEscaped: root.open = false
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "sessions"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                }
            }
        }

        Item {
            width: parent.width
            height: 34

            Row {
                anchors.right: parent.right
                spacing: 10

                PomodoroButton { label: "Cancel"; onClicked: root.open = false }
                PomodoroButton { label: "Save"; primary: true; onClicked: root.save() }
            }
        }
    }
}
