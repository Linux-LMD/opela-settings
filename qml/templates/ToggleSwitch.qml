import QtQuick
import Opela.Settings

// Interrupteur. L'état vient de « checked » ; « toggled » demande de le changer.
Pressable {
    id: root
    property bool checked: false
    signal toggled(bool checked)

    implicitWidth: 48
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    onClicked: root.toggled(!root.checked)

    Rectangle {
        anchors.centerIn: parent
        width: 48
        height: 26
        radius: 13
        color: root.checked ? SettingsTheme.accent : SettingsTheme.off

        Rectangle {
            x: root.checked ? parent.width - width - 3 : 3
            y: 3
            width: 20
            height: 20
            radius: 10
            color: SettingsTheme.accentInk

            Behavior on x { NumberAnimation { duration: 120 } }
        }
    }
}
