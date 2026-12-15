import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// Clipboard history menu backed by cliphist.
//
//   qs -p ~/.config/quickshell/dock ipc call clipboard toggle | show | hide
// (the dock's Clipboard button in the utils state calls toggle() directly)
//
// Keys:  Up/Down move · Enter copy · Shift+Delete remove entry · Esc close
// Mouse: click row = copy · x = remove entry · "Clear all" = wipe (asks twice)
// Look: same soft card + fade/grow motion as the bar's panels (needs SoftCard.qml and
// Divider.qml next to this file, i.e. in the dock folder too).
PanelWindow {
    id: root

    // ── State ──────────────────────────────────────────────
    property bool open: false
    property var entries: []          // parsed `cliphist list` lines
    property string query: ""
    property int cur: 0               // highlighted row
    property bool confirmWipe: false
    property var thumbReady: ({})     // id -> true once the file exists
    property var thumbWanted: []      // [{id, ext}] from the latest list
    property var thumbInflight: []    // ids being decoded right now

    readonly property string thumbDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-cliphist"

    readonly property var filtered: {
        const q = root.query.trim().toLowerCase();
        return q === "" ? root.entries
                        : root.entries.filter(e => e.text.toLowerCase().includes(q));
    }
    onFilteredChanged: cur = Math.max(0, Math.min(cur, filtered.length - 1))

    // ── Window: full-screen transparent overlay (click outside = close) ──
    function pickScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++)
            if (list[i].name === name) return list[i];
        return list[0];
    }

    screen: pickScreen()
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: open || card.opacity > 0.01

    WlrLayershell.namespace: "qs-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ── Actions ────────────────────────────────────────────
    function reload() { lister.running = true }

    function show() {
        query = "";
        search.text = "";
        cur = 0;
        confirmWipe = false;
        open = true;
        reload();
        Qt.callLater(() => search.forceActiveFocus());
    }

    function hide() {
        open = false;
        confirmWipe = false;
    }

    function toggle() { open ? hide() : show() }

    function choose(i) {
        const e = filtered[i];
        if (!e) return;
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", e.id]);
        hide();
    }

    function remove(i) {
        const e = filtered[i];
        if (!e) return;
        mutator.command = ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", e.raw];
        mutator.running = true;
    }

    function wipe() {
        if (!confirmWipe) {
            confirmWipe = true;
            confirmTimer.restart();
            return;
        }
        confirmWipe = false;
        thumbReady = ({});
        thumbWanted = [];
        mutator.command = ["sh", "-c", 'cliphist wipe; rm -rf "$1"', "sh", thumbDir];
        mutator.running = true;
    }

    function handleKey(e) {
        const n = filtered.length;
        if (e.key === Qt.Key_Escape) {
            hide();
            e.accepted = true;
        } else if (e.key === Qt.Key_Down) {
            if (n > 0) cur = Math.min(cur + 1, n - 1);
            list.positionViewAtIndex(cur, ListView.Contain);
            e.accepted = true;
        } else if (e.key === Qt.Key_Up) {
            if (n > 0) cur = Math.max(cur - 1, 0);
            list.positionViewAtIndex(cur, ListView.Contain);
            e.accepted = true;
        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            choose(cur);
            e.accepted = true;
        } else if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier)) {
            remove(cur);
            e.accepted = true;
        }
    }

    // `cliphist list` -> "<id>\t<preview>" per line. Images look like
    // "[[ binary data 12 KiB png 800x600 ]]".
    function parse(t) {
        const out = [];
        const imgs = [];
        for (const line of t.split("\n")) {
            const tab = line.indexOf("\t");
            if (tab < 1) continue;
            const id = line.slice(0, tab);
            const txt = line.slice(tab + 1);
            const m = txt.match(/^\[\[ binary data (.+?) (png|jpe?g|bmp|gif|webp|tiff?) (\d+x\d+) \]\]$/);
            out.push({
                id: id,
                raw: line,
                text: txt,
                image: m !== null,
                ext: m ? m[2] : "",
                info: m ? (m[1] + " · " + m[3]) : ""
            });
            if (m && imgs.length < 40) imgs.push({ id: id, ext: m[2] });
        }
        entries = out;
        thumbWanted = imgs;
        startThumbs();
    }

    function startThumbs() {
        if (thumbs.running) return;
        const missing = thumbWanted.filter(t => !thumbReady[t.id]);
        if (missing.length === 0) return;
        thumbInflight = missing.map(t => t.id);
        thumbs.command = [
            "sh", "-c",
            'd=$1; shift; mkdir -p "$d"; for e in "$@"; do id=${e%%:*}; f="$d/$id.${e#*:}"; [ -s "$f" ] || cliphist decode "$id" > "$f"; done',
            "sh", thumbDir
        ].concat(missing.map(t => t.id + ":" + t.ext));
        thumbs.running = true;
    }

    // ── Processes ──────────────────────────────────────────
    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
    }

    Process {
        id: mutator
        onExited: root.reload()
    }

    Process {
        id: thumbs
        onExited: {
            const r = Object.assign({}, root.thumbReady);
            for (const id of root.thumbInflight) r[id] = true;
            root.thumbReady = r;
            root.thumbInflight = [];
            root.startThumbs();
        }
    }
    
    Timer {
        id: confirmTimer
        interval: 3000
        onTriggered: root.confirmWipe = false
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.toggle() }
        function show(): void   { root.show() }
        function hide(): void   { root.hide() }
    }

    // ── UI ─────────────────────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: root.hide()
    }

    SoftCard {
        id: card
        width: 440
        height: col.implicitHeight + 16
        radius: 20
        clipContent: true
        x: (parent.width - width) / 2
        // Centered for the tallest the menu can get (search + 384 list + footer),
        // so the search box stays put while the list grows/shrinks as you type.
        y: Math.max(52, (parent.height - 500) / 2)

        // same motion as every panel: fade in while growing out of the top
        transformOrigin: Item.Top
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: Theme.animMed; easing.type: Easing.OutCubic } }
        Behavior on scale {
            NumberAnimation {
                duration: root.open ? Theme.animSlow : Theme.animMed
                easing.type: root.open ? Easing.OutBack : Easing.OutCubic
                easing.overshoot: 0.8
            }
        }

        // swallow clicks so they don't reach the click-outside area
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            x: 8
            y: 8
            width: card.width - 16
            spacing: 0

            // ── Search: a recessed pill ──
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 48

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: height / 2
                    color: Theme.trough
                    border.width: 1
                    border.color: search.activeFocus ? Qt.alpha(Theme.dim, 0.9) : Qt.alpha(Theme.border, 0.4)
                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 10

                        Text {
                            text: "\uf002"
                            color: search.activeFocus ? Theme.muted : Theme.dim
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            TextInput {
                                id: search
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                color: Theme.fg
                                selectionColor: Theme.border
                                selectedTextColor: Theme.accent
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                                clip: true
                                focus: true
                                onTextChanged: { root.query = text; root.cur = 0 }
                                Keys.onPressed: (e) => root.handleKey(e)
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: search.text === ""
                                text: "Search clipboard…"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                        }
                    }
                }
            }

            Divider { Layout.fillWidth: true; Layout.topMargin: 4 }

            // ── Entries ──
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.preferredHeight: root.filtered.length === 0 ? 64 : Math.min(contentHeight + 8, 384)
                topMargin: 4
                bottomMargin: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: ScriptModel { values: root.filtered }

                // One highlight that glides (and resizes) to the selected row
                currentIndex: root.cur
                highlightMoveDuration: 150
                highlightMoveVelocity: -1
                highlightResizeDuration: 150
                highlightResizeVelocity: -1
                highlight: Rectangle {
                    radius: 14
                    color: Qt.alpha(Theme.fg, 0.08)
                    border.width: 1
                    border.color: Qt.alpha(Theme.border, 0.5)
                }

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.cur

                    width: list.width
                    height: modelData.image ? 58 : 38

                    // click = copy, hover = highlight (only on real mouse movement)
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: root.cur = row.index
                        onClicked: root.choose(row.index)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 10

                        // text rows: small glyph
                        Text {
                            visible: !row.modelData.image
                            text: "\uf15c"
                            color: row.selected ? Theme.muted : Theme.dim
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize
                        }

                        // image rows: round-cornered thumbnail
                        ClippingRectangle {
                            visible: row.modelData.image
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                            radius: 10
                            color: Theme.trough
                            border.color: Qt.alpha(Theme.border, 0.6)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                visible: thumb.status !== Image.Ready
                                text: "\uf03e"
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize + 2
                            }
                            Image {
                                id: thumb
                                anchors.fill: parent
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(88, 88)
                                source: (row.modelData.image && root.thumbReady[row.modelData.id])
                                        ? "file://" + root.thumbDir + "/" + row.modelData.id + "." + row.modelData.ext
                                        : ""
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.image ? "Image" : row.modelData.text
                                color: row.selected ? Theme.fg : Theme.muted
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }
                            Text {
                                visible: row.modelData.image
                                text: row.modelData.info
                                color: Theme.dim
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                            }
                        }

                        // remove this entry: a round button that fades in on the selected row
                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 12
                            color: Qt.alpha(Theme.warn, delArea.containsMouse ? 0.22 : 0)
                            opacity: row.selected ? 1 : 0
                            scale: delArea.pressed ? 0.85 : 1
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                            Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: "\uf00d"
                                color: delArea.containsMouse ? Theme.warn : Theme.dim
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                            }
                            MouseArea {
                                id: delArea
                                anchors.fill: parent
                                enabled: row.selected
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.remove(row.index)
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.filtered.length === 0
                    text: root.entries.length === 0 ? "Clipboard is empty" : "No matches"
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize
                }
            }

            Divider { Layout.fillWidth: true }

            // ── Footer ──
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 4
                    spacing: 12

                    Text {
                        text: root.filtered.length + (root.query !== "" ? " of " + root.entries.length : "")
                              + (root.filtered.length === 1 ? " item" : " items")
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }

                    Text {
                        visible: !root.confirmWipe
                        text: "Enter copy · Shift+Del remove"
                        color: Theme.dim
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 3
                    }

                    Item { Layout.fillWidth: true }

                    // soft pill; turns warn-colored while it waits for the confirming click
                    Rectangle {
                        Layout.preferredWidth: clearLabel.implicitWidth + 22
                        Layout.preferredHeight: 26
                        radius: height / 2
                        color: root.confirmWipe ? Qt.alpha(Theme.warn, 0.16)
                             : Qt.alpha(Theme.fg, clearArea.containsMouse ? 0.10 : 0.04)
                        border.width: 1
                        border.color: root.confirmWipe ? Qt.alpha(Theme.warn, 0.7)
                                    : Qt.alpha(Theme.border, clearArea.containsMouse ? 0.9 : 0.5)
                        scale: clearArea.pressed ? 0.94 : 1
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Behavior on scale { NumberAnimation { duration: Theme.animSnap; easing.type: Easing.OutCubic } }

                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: root.confirmWipe ? "Click again to confirm" : "\uf1f8  Clear all"
                            color: root.confirmWipe ? Theme.warn : Theme.muted
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSize - 3
                        }

                        MouseArea {
                            id: clearArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.entries.length > 0
                            onClicked: root.wipe()
                        }
                    }
                }
            }
        }
    }
}
