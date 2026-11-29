pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Pastilles de couleur : options { key, label, color }.
Row {
    id: root
    property var options: []
    property string value
    signal picked(string key)

    Repeater {
        model: root.options
        delegate: Pressable {
            id: swatch
            required property var modelData
            readonly property bool current: root.value === modelData.key

            width: 44
            height: 44
            focusRadius: 22
            accessibleName: modelData.label
            Accessible.role: Accessible.RadioButton
            Accessible.checked: current
            onClicked: root.picked(modelData.key)

            Rectangle {
                anchors.centerIn: parent
                visible: swatch.current
                width: 36
                height: 36
                radius: 18
                color: "transparent"
                border.width: 2
                border.color: SettingsTheme.ink
            }

            Rectangle {
                anchors.centerIn: parent
                width: 26
                height: 26
                radius: 13
                color: swatch.modelData.color
            }
        }
    }
}
