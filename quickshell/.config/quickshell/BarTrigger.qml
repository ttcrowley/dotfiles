import Quickshell
import Quickshell.Wayland
import QtQuick

// Invisible strip on the bar's screen edge: touching it reveals the auto-hidden bar.
PanelWindow {
    id: trigger
    required property var modelData
    screen: modelData

    visible: !BarVisibility.pinned
    anchors {
        top: true
        left: true
        right: !BarState.vertical
        bottom: BarState.vertical
    }
    implicitWidth: BarState.vertical ? 3 : screen.width
    implicitHeight: BarState.vertical ? screen.height : 3
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    HoverHandler {
        onHoveredChanged: BarVisibility.edgeHovered = hovered
    }
}
