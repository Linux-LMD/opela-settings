import QtQuick
import Opela.Settings

// Un port Ethernet.
SettingsCard {
    id: root
    required property NetworkController controller
    required property var port          // voir NetworkController::ethernet_item
    property bool expanded: false
    readonly property bool busy: port.state === "connecting"

    SettingsRow {
        icon: Icons.ethernet
        title: "Ethernet (" + root.port.name + ")"
        subtitle: root.port.status

        Row {
            spacing: 8

            PushButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.port.state !== "unmanaged" && root.port.state !== "unplugged"
                text: root.port.state === "connected" ? "Déconnecter"
                      : root.busy ? "Annuler" : "Connecter"
                onClicked: root.port.state === "disconnected"
                           ? root.controller.connectEthernet(root.port.device, root.port.profile)
                           : root.controller.disconnectDevice(root.port.device)
            }

            IconButton {
                icon: root.expanded ? Icons.chevronUp : Icons.chevronDown
                accessibleName: (root.expanded ? "Masquer les détails de " : "Détails de ")
                                + root.port.name
                onClicked: root.expanded = !root.expanded
            }
        }
    }

    Column {
        visible: root.expanded
        width: parent.width

        SettingsRow {
            visible: root.port.profiles.length > 1
            title: "Profil"
            subtitle: "En choisir un l'active."
            stacked: true

            SegmentedControl {
                options: root.port.profiles
                value: root.port.profile
                onPicked: profile => root.controller.connectEthernet(root.port.device, profile)
            }
        }

        ConnectionDetails {
            controller: root.controller
            facts: root.port.details
            profile: root.port.profile
            device: root.port.device
            autoconnect: root.port.autoconnect
            metered: root.port.metered
            ipEditable: root.port.state !== "unmanaged"
            forgetLabel: "Supprimer le profil"
        }
    }
}
