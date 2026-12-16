import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: bar
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand   // lets popup text fields take keyboard focus
    required property var modelData
    screen: modelData

    readonly property bool vertical: BarState.vertical

    // Horizontal: top edge, full width.  Vertical: left edge, full height.
    anchors {
        top: true
        left: true
        right: !bar.vertical
        bottom: bar.vertical
    }
    // ── Auto-hide ──────────────────────────────────────────
    // `slide` goes 0 (fully shown) .. 1 (fully off-screen). It pushes the bar out
    // past its screen edge by animating the layer-shell margin.
    readonly property bool hovering: barHover.hovered || BarVisibility.edgeHovered
    readonly property bool wantShown:
        BarVisibility.pinned || hovering || BarVisibility.holdCount > 0
    property bool revealed: BarVisibility.pinned
    property real slide: revealed ? 0 : 1
    Behavior on slide { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

    onWantShownChanged: {
        if (wantShown) { hideTimer.stop(); revealed = true }
        else hideTimer.restart()
    }
    // Small grace period so brushing past the edge doesn't make it flicker
    Timer { id: hideTimer; interval: 500; onTriggered: bar.revealed = false }

    // Unmapped once fully hidden.
    // Always reserves space (Auto): the reserved strip is the bar's size plus its edge
    // margin, so it shrinks to 0 as the bar slides out and windows are pushed
    // aside instead of being covered, same as when pinned.
    visible: BarVisibility.pinned || revealed || slide < 1
    exclusionMode: ExclusionMode.Auto

    margins {
    top: bar.vertical ? 6 : Math.round(6 - bar.slide * (34 + 6))
    left: bar.vertical ? Math.round(0 - bar.slide * 40) : 0
    bottom: 0
}

    // Explicit size on both axes. (Requesting 0 and letting the compositor
    // stretch the surface did not re-apply when switching back to horizontal.)
    // Vertical height = screen height minus the 6px top + 6px bottom margins.
    implicitWidth: bar.vertical ? 40 : bar.screen.width
    implicitHeight: bar.vertical ? bar.screen.height - 6 : 34
    color: Theme.bg

    // Row of widgets in horizontal mode, column in vertical mode
    component Group: Grid {
        columns: bar.vertical ? 1 : Math.max(1, children.length)
        flow: Grid.LeftToRight
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }

    Item {
        anchors.fill: parent
        HoverHandler { id: barHover }

        // ── Start: top (vertical) / left (horizontal) ──
        Group {
            spacing: bar.vertical ? 16 : 30

            // Plain x/y (not conditional anchors: those left stale anchors behind
            // when toggling, which made the widgets pile up)
            x: bar.vertical ? (parent.width - width) / 2 : 12
            y: bar.vertical ? 12 : (parent.height - height) / 2

            ArchLogo {}
            Workspaces {}
        }

               // ── Center: clock + media in one container, centered as a unit ──
        Item {
            id: centerGroup
            readonly property real gap: 12

            width: bar.vertical ? Math.max(clock.width, media.visible ? media.width : 0)
                                : (media.visible ? media.width + gap : 0) + clock.width
            height: bar.vertical ? clock.height + (media.visible ? gap + media.height : 0)
                                 : Math.max(clock.height, media.height)

            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }

            MediaWidget {
                id: media
                x: bar.vertical ? (parent.width - width) / 2 : 0
                y: bar.vertical ? clock.height + centerGroup.gap : (parent.height - height) / 2

                // Horizontal only: hide while the clock shows the date
                opacity: (!bar.vertical && clock.hovered) ? 0 : 1
                enabled: bar.vertical || !clock.hovered
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }

            Clock {
                id: clock
                x: bar.vertical ? (parent.width - width) / 2
                                : (media.visible ? media.width + centerGroup.gap : 0)
                y: bar.vertical ? 0 : (parent.height - height) / 2
            }
        }

        // ── End: bottom (vertical) / right (horizontal) ──
        Group {
            spacing: bar.vertical ? 14 : 16

            x: bar.vertical ? (parent.width - width) / 2 : parent.width - width - 12
            y: bar.vertical ? parent.height - height - 12 : (parent.height - height) / 2

	    PolkitPrompt {}
	    Stats {}
            Volume {}
            Network {}
            Tray {}           // the tray pill: bottom of the vertical bar, right above QuickSettings
            QuickSettings {}
        }
    }
}
