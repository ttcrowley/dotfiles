import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick
import QtQuick.Layouts

// Polkit authentication agent, full-screen minimal look.
// Only ONE instance may run this (a session can have a single agent), so
// instantiate it in the bar's shell.qml only:  PolkitPrompt {}
Scope {
    id: root

    PolkitAgent { id: agent }

    // null whenever no authentication is in progress
    readonly property var flow: agent.flow

    function submit(): void {
        if (!flow || field.text.length === 0) return
        flow.submit(field.text)
    }
    function cancel(): void {
        if (flow) flow.cancelAuthenticationRequest()
    }

    readonly property bool hasError: flow !== null
                                     && flow.supplementaryIsError
                                     && flow.supplementaryMessage.length > 0

    PanelWindow {
        id: win
        visible: root.flow !== null
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "qs-polkit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        onVisibleChanged: if (visible) { field.text = ""; field.forceActiveFocus() }

        // Full-screen veil in the theme's background color (follows dark/light).
        // Needs a Hyprland layer rule (blur = true) on namespace "qs-polkit" to blur.
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.bg, 0.55)   // translucent so the compositor blur shows through
            opacity: win.visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMed } }
            MouseArea { anchors.fill: parent }   // swallow clicks
        }

        // Thick warning bar along the bottom edge of the screen
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: win.visible ? 8 : 0
            color: Theme.warn
            Behavior on height { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
        }

        // Centered content
        Item {
            id: content
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -20
            width: 380
            height: col.implicitHeight
            opacity: win.visible ? 1 : 0
            scale: win.visible ? 1 : 0.97
            Behavior on opacity { NumberAnimation { duration: Theme.animMed } }
            Behavior on scale   { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

            // horizontal shake on a wrong password
            transform: Translate { id: shake; x: 0 }
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shake; property: "x"; to: -10; duration: 40 }
                NumberAnimation { target: shake; property: "x"; to: 10;  duration: 70 }
                NumberAnimation { target: shake; property: "x"; to: -6;  duration: 60 }
                NumberAnimation { target: shake; property: "x"; to: 0;   duration: 40 }
            }

            ColumnLayout {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top }
                spacing: 12

                // Lock in a warning-colored ring
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 56
                    implicitHeight: 56
                    radius: 28
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.warn
                    Text {
                        anchors.centerIn: parent
                        text: "\uf023"
                        color: Theme.warn
                        font.family: Theme.font
                        font.pixelSize: 24
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 4
                    text: "Autenticação necessária"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 4
                    font.bold: true
                }

                // polkit message (turns into the error text after a wrong password)
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: !root.flow ? ""
                          : root.hasError ? root.flow.supplementaryMessage
                          : root.flow.message
                    color: root.hasError ? Theme.warn : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 2
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                }

                // Identity chip: shown only when polkit offers several users; click to cycle
                Rectangle {
                    visible: root.flow !== null && root.flow.identities.length > 1
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: idText.implicitWidth + 16
                    implicitHeight: 22
                    radius: Theme.radiusSmall
                    color: Theme.surface
                    Text {
                        id: idText
                        anchors.centerIn: parent
                        text: root.flow && root.flow.selectedIdentity
                              ? root.flow.selectedIdentity.displayName : ""
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const ids = root.flow.identities
                            let i = 0
                            for (let n = 0; n < ids.length; n++)
                                if (ids[n] === root.flow.selectedIdentity) i = n
                            root.flow.selectedIdentity = ids[(i + 1) % ids.length]
                        }
                    }
                }

                // Underline-style password field
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    implicitWidth: 280
                    implicitHeight: 44

                    TextInput {
                        id: field
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        horizontalAlignment: TextInput.AlignHCenter
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize + 2
                        font.letterSpacing: 2
                        echoMode: root.flow && root.flow.responseVisible
                                  ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "●"
                        selectByMouse: true
                        clip: true
                        enabled: root.flow !== null

                        onAccepted: root.submit()
                        Keys.onReturnPressed: root.submit()
                        Keys.onEnterPressed: root.submit()
                        Keys.onEscapePressed: root.cancel()
                    }

                    // placeholder = polkit's own prompt ("Password:")
                    Text {
                        anchors.centerIn: parent
                        visible: field.text.length === 0
                        text: root.flow ? root.flow.inputPrompt : ""
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }

                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 2
                        color: root.hasError ? Theme.warn : Theme.pop
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Enter confirma  ·  Esc cancela"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 3
                }
            }
        }
    }

    // Wrong password: polkit re-prompts, so clear the field, shake, refocus
    Connections {
        target: root.flow
        function onAuthenticationFailed() {
            field.text = ""
            shakeAnim.restart()
            field.forceActiveFocus()
        }
    }
}
