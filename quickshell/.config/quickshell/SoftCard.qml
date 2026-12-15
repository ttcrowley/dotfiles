import QtQuick
import QtQuick.Effects

// A raised surface: soft gradient fill, blurred drop shadow, hairline border and a faint
// highlight along the top edge. Colors all come from Theme (no new hues), so it follows the
// dark/light switch. Children go inside the card like in a normal Item.
//
// The shadow is painted OUTSIDE the card, so the window it lives in needs transparent room
// around it (the quick-settings overlay and the dock window are full screen, so they have it).
Item {
    id: card

    property real radius: Theme.radius
    property color topColor: Theme.surfaceHi
    property color bottomColor: Theme.surface
    property color edgeColor: Theme.edge   // e.g. Theme.warn for a critical notification
    property bool raised: true          // false = no drop shadow (flat, inside another card)
    property real depth: 1              // 0.5 = menus, 1 = panels, 1.6 = floating pills
    property color shadowTint: Theme.shadowColor   // e.g. a glow in the pop color
    property real shadowStrength: 1                // multiplies the shadow opacity
    property bool clipContent: false    // cut off content that spills out of the card
    default property alias content: inner.data

    // Invisible shape: it is the source the shadow is cast from
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: card.radius
        visible: false
        gradient: Gradient {
            GradientStop { position: 0.0; color: card.topColor }
            GradientStop { position: 1.0; color: card.bottomColor }
        }
    }

    MultiEffect {
        anchors.fill: shape
        source: shape
        shadowEnabled: card.raised
        shadowColor: card.shadowTint
        shadowOpacity: Math.min(1, Theme.shadowOpacity * card.shadowStrength)
        shadowBlur: Math.min(1, 0.55 + 0.25 * card.depth)
        shadowVerticalOffset: Math.round(7 * card.depth)
        shadowHorizontalOffset: 0
    }

    // Hairline border
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        color: "transparent"
        border { width: 1; color: card.edgeColor }
    }

    // Top glint: a 1px light line that fades out toward the corners
    Rectangle {
        x: card.radius
        y: 1
        width: Math.max(0, card.width - card.radius * 2)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(Theme.glint, 0) }
            GradientStop { position: 0.5; color: Theme.glint }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.glint, 0) }
        }
    }

    Item { id: inner; anchors.fill: parent; clip: card.clipContent }
}
