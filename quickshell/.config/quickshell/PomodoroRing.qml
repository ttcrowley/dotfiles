import QtQuick

// Wobbly circular progress with the time in the middle.
// `value` (0..1) is how much of the ring is filled. The wave drifts while `running`.
Item {
    id: root

    property real value: 1
    property string label: ""
    property string caption: ""          // small text above the number (FOCUS / BREAK)
    property bool running: false

    property color fillColor: "white"
    property color trackColor: "gray"
    property color textColor: "white"
    property string fontFamily: ""

    property real stroke: 8
    property real amplitude: 3      // wave height (px)
    property int waves: 16          // waves around a full circle (integer = seamless at 100%)
    property real phase: 0

    // Eased value actually drawn: linear while running (smooth drain), snappy curve otherwise
    property real shown: value
    Behavior on shown {
        NumberAnimation {
            duration: root.running ? 1000 : 500
            easing.type: root.running ? Easing.Linear : Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }

    FrameAnimation {
        running: root.running
        onTriggered: root.phase = (root.phase + frameTime * 3) % (Math.PI * 2)
    }

    onShownChanged: canvas.requestPaint()
    onPhaseChanged: canvas.requestPaint()
    onFillColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()

            const TAU = Math.PI * 2
            const start = -Math.PI / 2
            const cx = width / 2, cy = height / 2
            const r = Math.min(width, height) / 2 - root.stroke / 2 - root.amplitude - 1
            const f = Math.max(0, Math.min(1, root.shown))
            const gap = (root.stroke + 6) / r      // visible gap between arc and track (radians)

            ctx.lineWidth = root.stroke
            ctx.lineCap = "round"
            ctx.lineJoin = "round"

            // Track (the unfilled part, straight)
            ctx.strokeStyle = root.trackColor
            if (f < 0.004) {
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, TAU)
                ctx.stroke()
            } else {
                const a0 = start + f * TAU + gap
                const a1 = start + TAU - gap
                if (a1 - a0 > 0.02) {
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, a0, a1)
                    ctx.stroke()
                }
            }

            // Wavy fill
            if (f >= 0.004) {
                const span = f * TAU
                const n = Math.max(12, Math.ceil(span * r / 2))
                const amp = root.amplitude * Math.min(1, f / 0.06)   // soft start for tiny arcs

                ctx.strokeStyle = root.fillColor
                ctx.beginPath()
                for (let i = 0; i <= n; i++) {
                    const u = i / n
                    const a = start + u * span
                    const rr = r + amp * Math.sin(root.waves * u * span - root.phase)
                    const x = cx + rr * Math.cos(a)
                    const y = cy + rr * Math.sin(a)
                    if (i === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                if (f > 0.999) ctx.closePath()
                ctx.stroke()
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -26
        text: root.caption
        color: root.textColor
        opacity: 0.55
        font { family: root.fontFamily; pixelSize: 10; letterSpacing: 1.5 }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.caption !== "" ? 6 : 0
        text: root.label
        color: root.textColor
        font { family: root.fontFamily; pixelSize: 34; bold: true }
    }
}
