import QtQuick
import QtQuick.Shapes

// One icon family for the whole shell: 24x24 grid, round caps and joins, one heavy stroke.
// Closed shapes (lock body, moon, bell, arrow heads) are solid; open shapes (shackle, ring,
// shafts) are thick strokes. Paths are vectors, so `color` animates and follows the theme.
//
//   LineIcon { name: "power"; size: 34; color: Theme.red }
//
// Names: lock, moon, logout, reboot, power, bell, bellOff
// Every subpath starts with an absolute M so several can share one string.
Item {
    id: root

    property string name: ""
    property color color: Theme.dim
    property real size: 24
    property real weight: 2.4       // stroke width on the 24 grid: raise for a heavier look
    property bool solid: true       // false = outline only (old look)

    width: size
    height: size

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    // open shapes: drawn as strokes
    readonly property var strokes: ({
        lock: "M7 11V7a5 5 0 0 1 10 0v4",
        moon: "",
        logout: "M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M21 12H9",
        reboot: "M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8",
        power: "M12 2v10M18.4 6.6a9 9 0 1 1-12.77.04",
        bell: "M10.3 21a1.94 1.94 0 0 0 3.4 0",
        bellOff: "M8.7 3A6 6 0 0 1 18 8a21.3 21.3 0 0 0 .6 5"
            + "M17 17H3s3-2 3-9a4.67 4.67 0 0 1 .3-1.7"
            + "M10.3 21a1.94 1.94 0 0 0 3.4 0"
            + "M2 2l20 20"
    })

    // closed shapes: filled (and stroked, so the corners come out rounded)
    readonly property var fills: ({
        lock: "M5 11h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2z",
        moon: "M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z",
        logout: "M15 17.5l6-5.5-6-5.5z",
        reboot: "M21 3v5h-5z",
        bell: "M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9z"
    })

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer   // anti-aliased without MSAA (Qt >= 6.6)

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.weight
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.strokes[root.name] || "" }
        }
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.weight
            fillColor: root.solid ? root.color : "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.fills[root.name] || "" }
        }
    }
}
