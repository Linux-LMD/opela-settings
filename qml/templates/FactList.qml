pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Informations en lecture seule : [{ label, value }], disposées côte à côte.
Flow {
    id: root
    property var facts: []

    width: parent ? parent.width : 0
    spacing: 28

    Repeater {
        model: root.facts
        delegate: Column {
            id: fact
            required property var modelData
            spacing: 2

            Label {
                text: fact.modelData.label
                color: SettingsTheme.inkMuted
                font.pixelSize: SettingsTheme.fontSmall
            }

            Label {
                text: fact.modelData.value
                font.pixelSize: SettingsTheme.fontSmall
            }
        }
    }
}
