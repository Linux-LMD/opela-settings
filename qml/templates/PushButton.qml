import QtQuick
import Opela.Settings

// Bouton à texte ; « primary » pour l'action principale.
Pressable {
    id: root
    property string text
    property bool primary: false

    implicitWidth: Math.ceil(caption.implicitWidth) + 28
    implicitHeight: 34
    width: implicitWidth
    height: implicitHeight
    accessibleName: text
    opacity: enabled ? 1 : 0.55

    Rectangle {
        anchors.fill: parent
        radius: SettingsTheme.controlRadius
        color: root.primary ? (root.hovered ? Qt.darker(SettingsTheme.accent, 1.12) : SettingsTheme.accent)
                            : (root.hovered ? SettingsTheme.fill : SettingsTheme.card)
        border.width: root.primary ? 0 : 1
        border.color: SettingsTheme.controlBorder
    }

    Label {
        id: caption
        anchors.centerIn: parent
        text: root.text
        color: root.primary ? SettingsTheme.accentInk : SettingsTheme.ink
        font.pixelSize: SettingsTheme.fontSmall
        font.weight: Font.Medium
    }
}
