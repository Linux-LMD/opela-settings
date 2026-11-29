pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings
import Opela.Style

// Vignettes des fonds d'écran proposés (Theme.wallpapers).
Flow {
    id: root
    property string value
    signal picked(string key)

    width: parent ? parent.width : implicitWidth
    spacing: 12

    Repeater {
        model: Theme.wallpapers
        delegate: Pressable {
            id: option
            required property var modelData
            readonly property bool current: Theme.wallpaper(root.value).key === modelData.key

            width: 128
            height: 108
            accessibleName: modelData.label
            Accessible.role: Accessible.RadioButton
            Accessible.checked: current
            onClicked: root.picked(modelData.key)

            Rectangle {
                visible: option.current
                width: parent.width
                height: 86
                radius: 11
                color: "transparent"
                border.width: 2
                border.color: SettingsTheme.accent
            }

            Rectangle {
                x: 4
                y: 4
                width: 120
                height: 78
                radius: 8
                gradient: Gradient {
                    GradientStop { position: 0.0; color: option.modelData.top }
                    GradientStop { position: 1.0; color: option.modelData.bottom }
                }
            }

            Label {
                y: 90
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: option.modelData.label
                font.pixelSize: SettingsTheme.fontSmall
                font.weight: Font.Medium
            }
        }
    }
}
