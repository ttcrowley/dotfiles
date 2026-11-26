import QtQuick

// Task list for the submenu: click a row to make it current, the box to finish/reset it,
// the pencil (or double-click) to edit, the x to delete.
Column {
    id: root
    spacing: 8

    property int maxListHeight: 136

    signal addRequested()
    signal editRequested(int index)

    ListView {
        id: taskList
        width: parent.width
        height: Math.min(contentHeight, root.maxListHeight)
        visible: count > 0
        clip: true
        spacing: 2
        interactive: contentHeight > height
        model: PomodoroService.tasks

        delegate: Item {
            id: taskRow
            required property var modelData
            required property int index
            readonly property bool done: modelData.count >= modelData.target
            readonly property bool current: index === PomodoroService.currentTask

            width: taskList.width
            height: 32

            HoverHandler { id: rowHover }

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: taskRow.current ? Theme.surface : "transparent"
                border { color: taskRow.current ? Theme.border : "transparent"; width: 1 }
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: PomodoroService.pickTask(taskRow.index)
                onDoubleClicked: root.editRequested(taskRow.index)
            }

            Rectangle {
                id: box
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 5
                color: taskRow.done ? Theme.accent : "transparent"
                border { color: taskRow.done ? Theme.accent : Theme.muted; width: 1 }
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    anchors.centerIn: parent
                    visible: taskRow.done
                    text: "\uf00c"
                    color: Theme.bg
                    font { family: Theme.font; pixelSize: Theme.fontSize - 5; bold: true }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: PomodoroService.toggleTask(taskRow.index)
                }
            }

            Text {
                anchors.left: box.right
                anchors.leftMargin: 10
                anchors.right: countText.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: taskRow.modelData.text
                color: taskRow.done ? Theme.dim : taskRow.current ? Theme.fg : Theme.muted
                font {
                    family: Theme.font
                    pixelSize: Theme.fontSize - 1
                    strikeout: taskRow.done
                }
            }

            Text {
                id: countText
                anchors.right: actions.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: taskRow.modelData.count + "/" + taskRow.modelData.target
                color: Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
            }

            // Edit + delete, only while hovering the row
            Row {
                id: actions
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                opacity: rowHover.hovered ? 1 : 0
                enabled: rowHover.hovered
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                Text {
                    text: "\uf040"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.editRequested(taskRow.index)
                    }
                }
                Text {
                    text: "\uf00d"
                    color: Theme.dim
                    font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroService.removeTask(taskRow.index)
                    }
                }
            }
        }
    }

    // "Add a new task" -> opens the editor; the trash clears finished tasks
    Item {
        width: parent.width
        height: 32

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width - (PomodoroService.tasksDone > 0 ? 40 : 0)
            radius: 8
            color: "transparent"
            border { color: addArea.containsMouse ? Theme.muted : Theme.border; width: 1 }
            Behavior on width {
                NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            }
            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

            Text {
                anchors.centerIn: parent
                text: "\uf067  Add a new task"
                color: addArea.containsMouse ? Theme.fg : Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
            }
            MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.addRequested()
            }
        }

        Rectangle {
            anchors.right: parent.right
            width: 32
            height: 32
            radius: 8
            color: "transparent"
            border { color: clearArea.containsMouse ? Theme.muted : Theme.border; width: 1 }
            opacity: PomodoroService.tasksDone > 0 ? 1 : 0
            enabled: PomodoroService.tasksDone > 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMed } }
            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

            Text {
                anchors.centerIn: parent
                text: "\uf014"
                color: clearArea.containsMouse ? Theme.fg : Theme.dim
                font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
            }
            MouseArea {
                id: clearArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: PomodoroService.clearDoneTasks()
            }
        }
    }
}
