pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Choix unique parmi des options { value, label } ; passe à la ligne si nécessaire.
Rectangle {
    id: root
    property var options: []
    property var value
    signal picked(var value)

    function segmentWidth(label: string): real {
        return Math.ceil(metrics.advanceWidth(label)) + 28
    }

    implicitWidth: options.reduce((sum, option) => sum + segmentWidth(option.label), 6)
    implicitHeight: flow.height + 6
    width: parent ? Math.min(implicitWidth, parent.width) : implicitWidth
    radius: SettingsTheme.controlRadius
    color: SettingsTheme.fill

    // Mesuré en gras moyen pour que la sélection ne change pas les largeurs.
    FontMetrics {
        id: metrics
        font.family: SettingsTheme.fontFamily
        font.pixelSize: SettingsTheme.fontSmall
        font.weight: Font.Medium
    }

    Flow {
        id: flow
        x: 3
        y: 3
        width: root.width - 6

        Repeater {
            model: root.options
            delegate: Pressable {
                id: segment
                required property var modelData
                readonly property bool current: root.value === modelData.value

                width: root.segmentWidth(modelData.label)
                height: 32
                focusRadius: 6
                accessibleName: modelData.label
                Accessible.role: Accessible.RadioButton
                Accessible.checked: current
                onClicked: root.picked(modelData.value)

                // Ombre portée du segment choisi.
                Rectangle {
                    visible: segment.current
                    y: 1
                    width: parent.width
                    height: parent.height
                    radius: 6
                    color: "#1f000000"
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: segment.current ? SettingsTheme.card
                         : segment.hovered ? SettingsTheme.fillHover : "transparent"
                }

                Label {
                    anchors.centerIn: parent
                    text: segment.modelData.label
                    font.pixelSize: SettingsTheme.fontSmall
                    font.weight: segment.current ? Font.Medium : Font.Normal
                }
            }
        }
    }
}
