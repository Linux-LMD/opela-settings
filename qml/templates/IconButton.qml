import QtQuick
import Opela.Settings

// Bouton réduit à une icône ; « accessibleName » dit ce qu'il fait.
Pressable {
    id: root
    property string icon

    implicitWidth: 36
    implicitHeight: 36
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: SettingsTheme.controlRadius
        color: root.hovered ? SettingsTheme.fill : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        path: root.icon
        color: SettingsTheme.inkMuted
    }
}
