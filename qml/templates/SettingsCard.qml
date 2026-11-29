import QtQuick
import Opela.Settings

// Carte regroupant des SettingsRow.
Rectangle {
    default property alias rows: column.data

    width: parent ? parent.width : 0
    implicitHeight: column.height + 2
    radius: SettingsTheme.radius
    color: SettingsTheme.card
    border.width: 1
    border.color: SettingsTheme.cardBorder

    Column {
        id: column
        x: 20
        y: 1
        width: parent.width - 40
    }
}
