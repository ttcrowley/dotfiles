import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects

// Tray as a retractable pill that lives inside the bar.
// Collapsed: just the chevron. Expanded: the pill grows (towards the start of the
// bar group: left when horizontal, up when vertical) and the icons slide out from
// behind the chevron.
Item {
    id: tray

    readonly property bool vertical: BarState.vertical
    readonly property int count: SystemTray.items.values.length
    readonly property int iconSize: 18
    readonly property int iconSpacing: 10
    readonly property int thickness: 26      // pill height (horizontal) / width (vertical)
    readonly property int stripPad: 6        // padding at both ends of the icon strip
    readonly property real stripLength: count > 0
        ? count * iconSize + (count - 1) * iconSpacing + 2 * stripPad
        : 0

    // ── Open / close state ────────────────────────────────────
    property bool open: false
    // 0 (retracted) .. 1 (fully extended); everything below derives from it
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }

    // Hide the whole widget when nothing is in the tray
    visible: count > 0
    // The button's footprint along the bar shrinks to 0 as the pill opens, so the
    // opened pill is just the icons (no empty slot where the button was)
    readonly property real btnLen: thickness * (1 - progress)

    implicitWidth: !visible ? 0
        : vertical ? thickness : btnLen + progress * stripLength
    implicitHeight: !visible ? 0
        : vertical ? btnLen + progress * stripLength : thickness

    // If the last icon disappears while the pill is open, retract it
    onCountChanged: if (count === 0) tray.open = false

    // Keep the bar from auto-hiding while the pill is out
    onOpenChanged: BarVisibility.holdCount += open ? 1 : -1
    Component.onDestruction: if (open) BarVisibility.holdCount -= 1

    // Which tray context menu is currently showing, or null (opening one closes
    // any other).
    property var openPopup: null

    // Don't retract the pill out from under an open context menu
    property int contextMenusOpen: 0
    readonly property bool anyContextMenuOpen: contextMenusOpen > 0

    // Hover-driven: extends as soon as the mouse touches the pill,
    // retracts shortly after it leaves.
    HoverHandler {
        id: pillHover
        onHoveredChanged: if (hovered) tray.open = true
    }

    Timer {
        id: autoHide
        interval: 400
        running: tray.open && !pillHover.hovered && !tray.anyContextMenuOpen
        onTriggered: tray.open = false
    }

    // ── Pill background ───────────────────────────────────────
    // How visible the pill background is: shown on hover while retracted,
    // solid while extended
    property real bgAmount: Math.max(progress, chevMouse.containsMouse ? 1 : 0)
    Behavior on bgAmount { NumberAnimation { duration: Theme.animFast } }

    // Inverted pill: Theme.fg is light in the dark theme and dark in the light
    // theme, i.e. the opposite of the bar. Theme.bg is the matching contrast
    // color for what sits on the pill.
    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) / 2
        color: Theme.fg
        opacity: tray.bgAmount
    }

    // ── Icon strip (clipped, slides out from behind the chevron) ──
    Item {
        id: strip
        clip: true
        x: 0
        y: 0
        width: tray.vertical ? tray.thickness : tray.width - tray.btnLen
        height: tray.vertical ? tray.height - tray.btnLen : tray.thickness
        opacity: tray.progress

        Grid {
            id: iconGrid
            columns: tray.vertical ? 1 : Math.max(1, tray.count)
            spacing: tray.iconSpacing

            // Pinned to the chevron side so the icons emerge from it.
            // (Plain x/y rather than conditional anchors.)
            x: tray.vertical
                ? (strip.width - width) / 2
                : strip.width - width - tray.stripPad
            y: tray.vertical
                ? strip.height - height - tray.stripPad
                : (strip.height - height) / 2

            Repeater {
                model: SystemTray.items

                Item {
                    id: entry
                    required property SystemTrayItem modelData
                    readonly property bool mono: /mono|symbolic/i.test(String(modelData.icon))
                    width: tray.iconSize; height: tray.iconSize

                    QsMenuOpener { id: opener; menu: entry.modelData.menu }

                    PopupWindow {
                        id: popup
                        anchor.item: entry
                        anchor.edges: tray.vertical ? Edges.Right : Edges.Bottom
                        anchor.gravity: tray.vertical ? Edges.Right : Edges.Bottom
                        grabFocus: true
                        visible: false
                        color: "transparent"
                        implicitWidth: menuBox.implicitWidth
                        implicitHeight: menuBox.implicitHeight

                        onVisibleChanged: {
                            tray.contextMenusOpen += visible ? 1 : -1
                            if (visible) {
                                // A different icon's popup was open: close it first
                                if (tray.openPopup && tray.openPopup !== popup)
                                    tray.openPopup.visible = false
                                tray.openPopup = popup
                            } else if (tray.openPopup === popup) {
                                tray.openPopup = null
                            }
                        }

                        Rectangle {
                            id: menuBox
                            anchors.fill: parent
                            implicitWidth: 196
                            implicitHeight: col.implicitHeight + 16
                            radius: Theme.radius
                            color: Theme.bg
                            border.color: Theme.border

                            Column {
                                id: col
                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: opener.children

                                    Item {
                                        id: row
                                        required property var modelData
                                        width: 180
                                        height: modelData.isSeparator ? 9 : 28

                                        Rectangle {
                                            visible: row.modelData.isSeparator
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width; height: 1
                                            color: Theme.border
                                        }

                                        Rectangle {
                                            visible: !row.modelData.isSeparator
                                            anchors.fill: parent
                                            radius: Theme.radiusSmall
                                            color: Theme.surface
                                            opacity: rowMouse.containsMouse && row.modelData.enabled ? 1 : 0
                                        }

                                        Text {
                                            visible: !row.modelData.isSeparator
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: 10
                                            text: row.modelData.text
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontSize - 1
                                            color: row.modelData.enabled ? Theme.fg : Theme.dim
                                        }

                                        MouseArea {
                                            id: rowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !row.modelData.isSeparator && row.modelData.enabled
                                            onClicked: {
                                                row.modelData.triggered()
                                                popup.visible = false
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Hover highlight (a bit smaller than the pill so it stays inside it)
                    Rectangle {
                        anchors.centerIn: parent
                        width: 22; height: 22
                        radius: Theme.radiusSmall
                        color: Theme.bg
                        opacity: mouse.containsMouse ? 0.18 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                    }

                    IconImage {
                        anchors.centerIn: parent
                        width: tray.iconSize; height: tray.iconSize
                        source: entry.modelData.icon

                        layer.enabled: entry.mono
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.bg   // contrasts with the inverted pill
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        anchors.margins: -2
                        hoverEnabled: true
                        enabled: tray.open          // ignore clicks while retracted
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                        onClicked: ev => {
                            const it = entry.modelData
                            const isSteam = /steam/i.test(String(it.id) + " " + String(it.title))

                            if (ev.button === Qt.LeftButton && isSteam) {
                                Quickshell.execDetached(["steam", "steam://open/main"])
                            } else if (ev.button === Qt.LeftButton && !it.onlyMenu) {
                                it.activate()
                            } else if (ev.button === Qt.MiddleButton) {
                                it.secondaryActivate()
                            } else if (it.hasMenu) {
                                popup.visible = !popup.visible
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Chevron (always visible, at the end of the pill) ──────
    Item {
        id: chevBtn
        width: tray.vertical ? tray.thickness : tray.btnLen
        height: tray.vertical ? tray.btnLen : tray.thickness
        x: tray.vertical ? 0 : tray.width - width
        y: tray.vertical ? tray.height - height : 0

        Text {
            anchors.centerIn: parent
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 2
            text: tray.vertical ? "\uf141" : "\uf141"     // ellipsis
            opacity: 1 - tray.progress                    // fades away as the pill opens
            // Muted on the bar, contrast color once the pill is behind it
            color: Qt.tint(Theme.muted, Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, tray.bgAmount))
        }

        MouseArea {
            id: chevMouse
            anchors.fill: parent
            hoverEnabled: true
        }
    }
}
