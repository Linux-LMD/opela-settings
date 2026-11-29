import QtQuick
import Opela.Settings

Pressable {
    id: root
    property string icon

    width: 44
    height: 44
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent
        radius: SettingsTheme.controlRadius
        color: root.hovered && root.enabled ? SettingsTheme.fill : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        path: root.icon
    }
}
