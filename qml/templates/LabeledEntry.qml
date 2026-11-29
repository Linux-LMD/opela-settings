import QtQuick
import Opela.Settings

// Champ de saisie surmonté de son libellé.
Column {
    id: root
    property string label
    property alias text: entry.text
    property alias placeholder: entry.placeholder
    property alias secret: entry.secret
    signal accepted()

    function focusInput() {
        entry.focusInput()
    }

    spacing: 4

    Label {
        text: root.label
        color: SettingsTheme.inkMuted
        font.pixelSize: SettingsTheme.fontSmall
    }

    TextEntry {
        id: entry
        width: root.width
        accessibleName: root.label
        onAccepted: root.accepted()
    }
}
