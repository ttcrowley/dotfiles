pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Shared notification state, so Notifications.qml (the daemon + panel),
// the bar's NotificationBell and IPC calls all talk about the same things.
Singleton {
    // History panel open/closed.
    property bool historyOpen: false

    // Notifications that arrived while the panel was closed (the bell badge).
    // Opening the panel marks them all as seen.
    property int unread: 0

    // Do Not Disturb as it really is right now (manual switch or Notifications.dnd).
    // Written by Notifications.qml; read-only for everyone else.
    property bool dnd: false

    // Manual DND switch (bell right-click, panel button, IPC). Kept apart from
    // Notifications.dnd so it never overwrites a binding on that property.
    property bool manualDnd: false

    property bool soundEnabled: true

    // When the panel was last closed by a click outside it. The bell uses this
    // so the click that closes the panel doesn't instantly reopen it.
    property real lastClosedAt: 0

    function toggleHistory() {
        if (!historyOpen && Date.now() - lastClosedAt < 250)
            return;
        historyOpen = !historyOpen;
    }

    // Unread notifications per app (desktop-entry id, else the app name), for the dock's
    // badges. The dock is another Quickshell process, so this is published to a small file in
    // the runtime dir (tmpfs, wiped at logout) that the dock watches.
    property var unreadByApp: ({})

    function noteUnread(key) {
        const k = (key ?? "").toString().trim().toLowerCase();
        if (k === "") return;
        const m = Object.assign({}, unreadByApp);
        m[k] = (m[k] ?? 0) + 1;
        unreadByApp = m;
    }

    function clearUnread() {
        unreadByApp = ({});
    }

    onUnreadByAppChanged: badgeFile.setText(JSON.stringify(unreadByApp))
    Component.onCompleted: badgeFile.setText(JSON.stringify(unreadByApp))

    FileView {
        id: badgeFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/qs-notif-badges.json"
    }

    onHistoryOpenChanged: if (historyOpen) {
        unread = 0;
        clearUnread();
    }
}
