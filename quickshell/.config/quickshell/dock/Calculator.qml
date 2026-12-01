import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Floating, draggable calculator with history (Windows-calculator style).
// Opened from the dock's utils state via calculator.toggle().
// Needs: libqalculate (qalc) and wl-clipboard (wl-copy).
PanelWindow {
    id: root

    property bool open: false
    function toggle(): void { open = !open }

    // the window covers the whole screen but is click-through everywhere except the card
    // (see "mask" below); dragging moves the card inside the window, so it stays smooth.
    property bool placed: false

    property string result: ""      // last successful evaluation (used by "=")
    property string shown: "0"      // big number on the display
    property bool fresh: false      // true right after "=": next digit starts a new calculation
    property bool showHistory: false
    property bool grabKeys: false   // brief exclusive keyboard focus right after opening

    readonly property int btnW: 76
    readonly property int btnH: 44

    visible: open || card.opacity > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    anchors.left: true
    anchors.right: true
    anchors.bottom: true
    mask: Region { item: card }

    WlrLayershell.namespace: "dock-calculator"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: !open ? WlrKeyboardFocus.None
        : (grabKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)

    Timer {
        id: grabTimer
        interval: 350
        onTriggered: root.grabKeys = false
    }

    onOpenChanged: {
        if (open) {
            if (!placed) {
                const sw = root.screen ? root.screen.width : 1920
                const sh = root.screen ? root.screen.height : 1080
                card.x = Math.round((sw - card.width) / 2)
                card.y = Math.max(40, sh - card.height - 140)
                placed = true
            }
            showHistory = false
            grabKeys = true
            grabTimer.restart()
            Qt.callLater(() => input.forceActiveFocus())
        }
    }

    // ---------- logic ----------

    // Normalise the expression for qalc.
    // "20% of 80" -> "(20/100)*80" (qalc reads "of" as something else and returns rem(...)).
    function prep(s) {
        return s.replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-")
                .replace(/(\d+(?:[.,]\d+)?)\s*%\s*of\s+/gi, "($1/100)*")
    }

    function press(t) {
        input.forceActiveFocus()
        if (t === "=") { commit(); return }
        if (t === "C")  { input.text = ""; fresh = false; return }
        if (t === "CE") { input.text = input.text.replace(/[\d.]+%?\s*$/, ""); return }
        if (t === "⌫")  { input.text = input.text.slice(0, -1); return }
        if (t === "1/x") { wrap("1/(", ")"); return }
        if (t === "x²")  { wrap("(", ")^2"); return }
        if (t === "√x")  { wrap("sqrt(", ")"); return }
        if (t === "±") {
            if (input.text === "") input.insert(0, "-")
            else wrap("-(", ")")
            return
        }
        if (fresh && /^[0-9.]$/.test(t)) input.text = ""
        fresh = false
        input.insert(input.cursorPosition, t)
    }

    function wrap(pre, post) {
        if (input.text === "") return
        input.text = pre + input.text + post
        fresh = false
    }

    function commit() {
        if (result === "" || input.text === "") return
        history.insert(0, { expr: input.text, res: result })
        while (history.count > 40) history.remove(history.count - 1)
        fresh = true
        input.text = result
    }

    function copyResult() {
        Quickshell.execDetached(["wl-copy", shown])
    }

    Process {
        id: qalc
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim()
                if (out !== "" && !/error/i.test(out)) {
                    root.result = out
                    root.shown = out
                }
            }
        }
    }

    Timer {
        id: debounce
        interval: 100
        onTriggered: {
            const expr = root.prep(input.text.trim())
            if (expr === "") {
                root.result = ""
                root.shown = "0"
                return
            }
            // don't evaluate half-typed expressions like "5+"
            if (/[+\-*\/^(]\s*$/.test(expr)) return
            if (qalc.running) {
                debounce.restart()
                return
            }
            qalc.command = ["qalc", "-t", expr]
            qalc.running = true
        }
    }

    ListModel { id: history }

    // ---------- UI ----------

    Rectangle {
        id: card
        width: 340
        height: 460
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border
        opacity: root.open ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // ----- title bar (drag here) -----
            Item {
                width: parent.width
                height: 32

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    drag.target: card
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0
                    drag.maximumX: root.width - card.width
                    drag.minimumY: 0
                    drag.maximumY: root.height - card.height
                }

                Text {
                    anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
                    text: "\uf1ec   Calculator"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 4

                    Item {
                        width: 30; height: 30
                        Text {
                            anchors.centerIn: parent
                            text: "\uf1da"
                            color: root.showHistory ? Theme.fg : Theme.dim
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.showHistory = !root.showHistory
                        }
                    }
                    Item {
                        width: 30; height: 30
                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize + 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.open = false
                        }
                    }
                }
            }

            // ----- display -----
            Item {
                width: parent.width
                height: 96

                TextInput {
                    id: input
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 28
                    horizontalAlignment: TextInput.AlignRight
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.dim
                    selectionColor: Theme.border
                    selectedTextColor: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 1
                    selectByMouse: true
                    clip: true

                    onTextChanged: debounce.restart()
                    onAccepted: root.commit()
                    Keys.onEscapePressed: root.open = false
                }

                Text {
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                    height: 60
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                    text: root.shown
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 18
                    font.bold: true
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 16

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.copyResult()   // click the result to copy it
                    }
                }
            }

            // ----- buttons / history -----
            Item {
                width: parent.width
                height: 6 * root.btnH + 5 * 4

                Grid {
                    id: pad
                    visible: !root.showHistory
                    columns: 4
                    spacing: 4

                    Repeater {
                        model: [
                            { t: "%",  k: "fn"  }, { t: "CE", k: "fn" }, { t: "C",  k: "fn" }, { t: "⌫", k: "fn" },
                            { t: "1/x", k: "fn" }, { t: "x²", k: "fn" }, { t: "√x", k: "fn" }, { t: "÷", k: "fn" },
                            { t: "7",  k: "num" }, { t: "8",  k: "num" }, { t: "9", k: "num" }, { t: "×", k: "fn" },
                            { t: "4",  k: "num" }, { t: "5",  k: "num" }, { t: "6", k: "num" }, { t: "−", k: "fn" },
                            { t: "1",  k: "num" }, { t: "2",  k: "num" }, { t: "3", k: "num" }, { t: "+", k: "fn" },
                            { t: "±",  k: "fn"  }, { t: "0",  k: "num" }, { t: ".", k: "num" }, { t: "=", k: "eq" }
                        ]
                        CalcButton {
                            width: root.btnW
                            height: root.btnH
                            label: modelData.t
                            kind: modelData.k
                            onClicked: root.press(modelData.t)
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    visible: root.showHistory

                    ListView {
                        id: list
                        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: clearRow.top }
                        clip: true
                        spacing: 2
                        model: history

                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 56
                            radius: Math.max(4, Theme.radius - 6)
                            color: hma.containsMouse ? Theme.surface : "transparent"

                            Column {
                                x: 10
                                width: parent.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideLeft
                                    text: model.expr + " ="
                                    color: Theme.dim
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize - 2
                                }
                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideLeft
                                    text: model.res
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSize + 5
                                    font.bold: true
                                }
                            }
                            MouseArea {
                                id: hma
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    input.text = model.res
                                    root.fresh = true
                                    root.showHistory = false
                                    input.forceActiveFocus()
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: list
                        visible: history.count === 0
                        text: "There's no history yet"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize
                    }

                    Item {
                        id: clearRow
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 32
                        visible: history.count > 0

                        Text {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: "\uf1f8   Clear history"
                            color: Theme.dim
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 1
                            MouseArea {
                                anchors.fill: parent
                                onClicked: history.clear()
                            }
                        }
                    }
                }
            }
        }
    }
}
