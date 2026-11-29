import QtQuick
import Opela.Settings

// Case à cocher avec son libellé. L'état vient de « checked » ; « toggled » demande de le changer.
Pressable {
    id: root
    property string text
    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: content.implicitWidth + 8
    implicitHeight: 34
    width: implicitWidth
    height: implicitHeight
    accessibleName: text
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    onClicked: root.toggled(!root.checked)

    Row {
        id: content
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: Math.min(4, SettingsTheme.controlRadius)
            color: root.checked ? SettingsTheme.accent : SettingsTheme.card
            border.width: root.checked ? 0 : 1
            border.color: SettingsTheme.off

            Icon {
                visible: root.checked
                anchors.centerIn: parent
                size: 16
                path: Icons.check
                color: SettingsTheme.accentInk
            }
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: SettingsTheme.fontSmall
        }
    }
}
