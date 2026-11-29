pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Détails d'un appareil connu : type, adresse, connexion automatique et suppression.
Item {
    id: root
    property string kind
    property string address
    property bool trusted: false
    signal trustToggled(bool trusted)
    signal removeRequested()

    width: parent ? parent.width : 0
    implicitHeight: flow.height + 28

    Rectangle {
        width: parent.width
        height: 1
        color: SettingsTheme.divider
    }

    Flow {
        id: flow
        y: 14
        width: parent.width
        spacing: 28

        Repeater {
            model: [{ key: "Type", value: root.kind }, { key: "Adresse", value: root.address }]
            delegate: Column {
                id: fact
                required property var modelData
                spacing: 2

                Label {
                    text: fact.modelData.key
                    color: SettingsTheme.inkMuted
                    font.pixelSize: SettingsTheme.fontSmall
                }

                Label {
                    text: fact.modelData.value
                    font.pixelSize: SettingsTheme.fontSmall
                }
            }
        }

        CheckOption {
            text: "Connexion automatique"
            checked: root.trusted
            onToggled: trusted => root.trustToggled(trusted)
        }

        PushButton {
            text: "Supprimer l'appareil"
            onClicked: root.removeRequested()
        }
    }
}
