pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Choix du thème, avec une miniature par option.
Row {
    id: root
    property string value
    signal picked(string key)

    spacing: 12

    Repeater {
        model: [
            { key: "light", label: "Clair",  left: "#FAFAFB", right: "#E4E6EB", ink: "#1A1D23" },
            { key: "dark",  label: "Sombre", left: "#1C1F26", right: "#2A2E38", ink: "#F1F2F5" },
            { key: "auto",  label: "Auto",   left: "#FAFAFB", right: "#1C1F26", ink: "#1A1D23" }
        ]
        delegate: Pressable {
            id: option
            required property var modelData
            readonly property bool current: root.value === modelData.key

            width: 104
            height: 92
            accessibleName: modelData.label
            Accessible.role: Accessible.RadioButton
            Accessible.checked: current
            onClicked: root.picked(modelData.key)

            Rectangle {
                visible: option.current
                x: -4
                y: -1
                width: parent.width + 8
                height: 70
                radius: 11
                color: "transparent"
                border.width: 2
                border.color: SettingsTheme.accent
            }

            Rectangle {
                y: 3
                width: parent.width
                height: 62
                radius: 8
                color: SettingsTheme.controlBorder

                Row {
                    x: 1
                    y: 1

                    Rectangle {
                        width: 51
                        height: 60
                        radius: 7
                        color: option.modelData.left

                        // Carré les coins intérieurs.
                        Rectangle { x: parent.width - 8; width: 8; height: parent.height; color: parent.color }
                        Rectangle { x: 8; y: 8; width: 26; height: 5; radius: 3; color: option.modelData.ink }
                    }

                    Rectangle {
                        width: 51
                        height: 60
                        radius: 7
                        color: option.modelData.right

                        Rectangle { width: 8; height: parent.height; color: parent.color }
                    }
                }
            }

            Label {
                y: 73
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: option.modelData.label
                font.pixelSize: SettingsTheme.fontSmall
                font.weight: Font.Medium
            }
        }
    }
}
