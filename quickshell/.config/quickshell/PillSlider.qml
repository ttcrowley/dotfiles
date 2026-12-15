import QtQuick

// Pill slider (volume), 0 to 1, in the style of the Android volume panel: a recessed track, a soft
// gradient fill that grows from the left (or from the bottom when `vertical`), and a round
// cap at the base of the fill that can hold an icon (click it = iconClicked()).
// Click or drag to set it, mouse wheel for +/- 5 %. moved() is emitted for user input only,
// so the owner decides what to do with the value (no binding loops with PipeWire).
Item {
    id: s

    property real value: 0
    property bool muted: false
    property bool vertical: false
    property string icon: ""            // glyph on the cap; "" = plain round cap
    property bool wheelEnabled: true
    // Color of the icon (and of the value text) that sit on the fill
    property color iconColor: Theme.bg
    // Optional number shown inside the fill (horizontal only). It is invisible at rest and
    // fades in softly while the value changes, then fades out again. "" = off.
    property string valueText: ""
    property real hintOpacity: 0.7
    // Fill gradient: fillTip is the leading end, fillBase the end next to the cap.
    // Swap in Theme.fg / Theme.muted here for a pure grayscale slider.
    property color fillTip: Qt.lighter(Theme.pop, 1.14)
    property color fillBase: Theme.pop

    readonly property bool pressed: area.pressed
    signal moved(real v)
    signal iconClicked()
    signal iconRightClicked()

    readonly property real shown: Math.max(0, Math.min(1, value))
    readonly property real thick: vertical ? width : height
    readonly property real span: vertical ? height : width
    readonly property real pad: 3

    // Fill length: never shorter than the cap, so 0 % still shows the round button
    property real len: thick + shown * Math.max(0, span - thick)
    Behavior on len {
        enabled: !area.pressed
        NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic }
    }

    // the value text pops up on every change, stays a moment, then fades
    property bool hintOn: false
    Timer { id: hintTimer; interval: 900; onTriggered: s.hintOn = false }
    property bool ready: false
    Component.onCompleted: Qt.callLater(() => ready = true)
    onValueChanged: if (ready && valueText !== "") { hintOn = true; hintTimer.restart() }

    property color tipColor: muted ? Qt.lighter(Theme.dim, 1.1) : fillTip
    property color baseColor: muted ? Theme.dim : fillBase
    Behavior on tipColor  { ColorAnimation { duration: Theme.animFast } }
    Behavior on baseColor { ColorAnimation { duration: Theme.animFast } }

    implicitWidth: vertical ? 44 : 120
    implicitHeight: vertical ? 160 : 36

    HoverHandler { id: hov }

    // Recessed track
    Rectangle {
        anchors.fill: parent
        radius: s.thick / 2
        color: Theme.trough
        border {
            width: 1
            color: hov.hovered ? Theme.edge : Qt.alpha(Theme.border, 0.35)
        }
        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
    }

    // Fill
    Rectangle {
        id: fill
        x: s.pad
        y: s.vertical ? s.height - s.pad - height : s.pad
        width: s.vertical ? s.thick - s.pad * 2 : Math.max(0, s.len - s.pad * 2)
        height: s.vertical ? Math.max(0, s.len - s.pad * 2) : s.thick - s.pad * 2
        radius: Math.min(width, height) / 2
        gradient: Gradient {
            orientation: s.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: 0.0; color: s.vertical ? s.tipColor : s.baseColor }
            GradientStop { position: 1.0; color: s.vertical ? s.baseColor : s.tipColor }
        }
    }

    // Value inside the fill, right-aligned to its leading edge; hidden if the fill is too short
    Text {
        id: valueLabel
        readonly property real fillEnd: fill.x + fill.width
        readonly property bool fits: fill.width >= (s.thick - s.pad * 2) + width + 18
        visible: !s.vertical && s.valueText !== "" && opacity > 0.01
        text: s.valueText
        color: s.iconColor
        x: fillEnd - width - 12
        y: (s.height - height) / 2
        opacity: ((s.hintOn || area.pressed) && fits) ? s.hintOpacity : 0
        Behavior on opacity { NumberAnimation { duration: (s.hintOn || area.pressed) ? 140 : 320 } }
        font { family: Theme.font; pixelSize: Math.max(10, Math.round(s.thick * 0.36)) }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        // The fill's leading edge follows the pointer
        function update(mouse) {
            const pos = s.vertical ? s.height - mouse.y : mouse.x
            s.moved(Math.max(0, Math.min(1, (pos - s.thick) / Math.max(1, s.span - s.thick))))
        }
        onPressed: mouse => update(mouse)
        onPositionChanged: mouse => { if (pressed) update(mouse) }
        onWheel: wheel => {
            if (!s.wheelEnabled) { wheel.accepted = false; return }
            s.moved(Math.max(0, Math.min(1, s.shown + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }

    // Cap with the icon (above the drag area; a click toggles, e.g. mute)
    Item {
        id: cap
        visible: s.icon !== ""
        x: s.pad
        y: s.vertical ? s.height - s.pad - height : s.pad
        width: s.thick - s.pad * 2
        height: width
        scale: capArea.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

        Text {
            anchors.centerIn: parent
            text: s.icon
            color: s.iconColor
            font { family: Theme.font; pixelSize: Math.round(cap.height * 0.55) }
        }
        MouseArea {
            id: capArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? s.iconRightClicked() : s.iconClicked()
        }
    }
}
