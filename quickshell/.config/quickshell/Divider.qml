import QtQuick

// Faint 1px line that fades out toward both ends. Set the width where you use it.
Rectangle {
    height: 1
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: Qt.alpha(Theme.border, 0) }
        GradientStop { position: 0.2; color: Qt.alpha(Theme.border, 0.7) }
        GradientStop { position: 0.8; color: Qt.alpha(Theme.border, 0.7) }
        GradientStop { position: 1.0; color: Qt.alpha(Theme.border, 0) }
    }
}
