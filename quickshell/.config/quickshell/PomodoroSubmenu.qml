import QtQuick

// Retractable section at the bottom of the card. The header is always visible;
// clicking it slides the body open downward. Put anything inside it as children
// (they land in the body): the YouTube player and the tasks go here later.
Item {
    id: root

    property string title: "Tasks"
    property string badge: ""          // small text next to the chevron, e.g. "2/5"
    property bool expanded: false
    property int bodyHeight: 150       // height wanted right now (animates when it changes)
    property int maxBodyHeight: 150    // the popup window is sized for this
    readonly property int headerHeight: 40

    // 0 = retracted, 1 = open
    property real t: expanded ? 1 : 0
    Behavior on t {
        NumberAnimation {
            duration: root.expanded ? 340 : 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }

    default property alias content: body.data

    property real shownBody: bodyHeight
    Behavior on shownBody {
        NumberAnimation {
            duration: 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }
    }

    implicitHeight: headerHeight + shownBody * t
    height: implicitHeight
    clip: true

    // Background of the whole submenu: a tone between the card (Theme.bg) and Theme.surface.
    // Raise the 0.5 for a stronger tone, lower it for a subtler one (0 = same as the card).
    // It's pulled up by one radius and clipped by this item, so only the bottom corners are
    // rounded, matching the card.
    Rectangle {
        x: 1
        y: -Theme.radius
        width: parent.width - 2
        height: parent.height + Theme.radius - 1
        radius: Theme.radius - 1
        color: Qt.tint(Theme.bg, Qt.alpha(Theme.surface, 0.5))
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Divider above the header
    Rectangle {
        x: 20
        width: parent.width - 40
        height: 1
        color: Theme.surface
    }

    Item {
        id: header
        width: parent.width
        height: root.headerHeight

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            color: area.containsMouse || root.expanded ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }

        Text {
            anchors.right: chevron.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            visible: root.badge !== ""
            text: root.badge
            color: Theme.dim
            font { family: Theme.font; pixelSize: Theme.fontSize - 2 }
        }

        Text {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: "\uf078"
            rotation: root.t * 180
            color: area.containsMouse || root.expanded ? Theme.fg : Theme.dim
            font { family: Theme.font; pixelSize: Theme.fontSize - 3 }
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    Item {
        id: body
        y: root.headerHeight
        width: parent.width
        height: root.maxBodyHeight
        opacity: root.t
    }
}
