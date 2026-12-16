import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects

// Tray as a pill that lives inside the bar and is always open: just the icons,
// on a surface a touch different from the bar's, so it reads as its own thing.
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

    // Hide the whole widget when nothing is in the tray
    visible: count > 0

    implicitWidth: !visible ? 0 : vertical ? thickness : stripLength
    implicitHeight: !visible ? 0 : vertical ? stripLength : thickness

    // Which tray context menu is currently showing, or null (opening one closes
    // any other).
    property var openPopup: null

    // How many context menus are showing
    property int contextMenusOpen: 0
    readonly property bool anyContextMenuOpen: contextMenusOpen > 0

    // ── Pill background ───────────────────────────────────────
    // One step further from the bar than before: Theme.bg with 13 % of the text color mixed in
    // (was 7 %). Darker in the light theme; in the dark one, where the bar is already almost
    // black, it can only get a little lighter.
    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) / 2
        color: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.13))
    }

    // ── Icons ─────────────────────────────────────────────────
    Item {
        id: strip
        clip: true
        x: 0
        y: 0
        width: tray.width
        height: tray.height

        Grid {
            id: iconGrid
            columns: tray.vertical ? 1 : Math.max(1, tray.count)
            spacing: tray.iconSpacing

            // Plain x/y rather than conditional anchors.
            x: tray.vertical
                ? (strip.width - width) / 2
                : tray.stripPad
            y: tray.vertical
                ? tray.stripPad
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
                        color: Theme.fg
                        opacity: mouse.containsMouse ? 0.1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                    }

                    IconImage {
                        anchors.centerIn: parent
                        width: tray.iconSize; height: tray.iconSize
                        source: entry.modelData.icon

                        layer.enabled: entry.mono
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.fg   // mono icons take the text color
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        anchors.margins: -2
                        hoverEnabled: true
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
}
