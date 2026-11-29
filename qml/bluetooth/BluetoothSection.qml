pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Contenu Bluetooth de la page « Bluetooth et appareils » : appareils connectés, interrupteur,
// appareils appairés puis appareils à proximité.
Column {
    id: root
    required property BluetoothController controller
    property string expandedPath      // appareil dont les détails sont ouverts
    readonly property alias nearbyHeading: nearbyTitle
    signal addRequested()

    function toggleDetails(path: string) {
        let expandedPath = expandedPath === path ? "" : path
    }

    function strengthLabel(strength: int): string {
        return ["", "signal faible", "signal moyen", "signal fort"][strength] ?? ""
    }

    width: parent ? parent.width : 0
    spacing: SettingsTheme.gap

    SettingsCard {
        visible: root.controller.error !== ""

        SettingsRow {
            icon: Icons.about
            title: "Un problème est survenu"
            subtitle: root.controller.error

            PushButton {
                text: "Fermer"
                onClicked: root.controller.clearError()
            }
        }
    }

    Flow {
        width: parent.width
        spacing: 8
        visible: root.controller.powered

        Repeater {
            model: root.controller.connectedDevices
            delegate: ConnectedDeviceCard {
                required property string devicePath
                required property string operation

                busy: operation !== ""
                expanded: root.expandedPath === devicePath
                onDetailsRequested: root.toggleDetails(devicePath)
                onDisconnectRequested: root.controller.disconnectDevice(devicePath)

                required name
                required type
                required battery
            }
        }

        Pressable {
            width: 196
            height: 160
            focusRadius: SettingsTheme.radius
            accessibleName: "Ajouter un appareil"
            onClicked: {
                root.controller.search()
                root.addRequested()
            }

            Rectangle {
                anchors.fill: parent
                radius: SettingsTheme.radius
                color: parent.hovered ? SettingsTheme.fill : SettingsTheme.card
                border.width: 1
                border.color: SettingsTheme.cardBorder
            }

            Column {
                anchors.centerIn: parent
                spacing: 10

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 26
                    path: Icons.add
                    color: SettingsTheme.inkSoft
                }

                Label {
                    text: "Ajouter un appareil"
                    color: SettingsTheme.inkSoft
                }
            }
        }
    }

    // Détails d'un appareil connecté, sous les tuiles.
    Repeater {
        model: root.controller.connectedDevices
        delegate: SettingsCard {
            id: connectedDetails
            required property string devicePath
            required property string name
            required property string type
            required property string address
            required property bool trusted

            visible: root.expandedPath === devicePath

            SettingsRow {
                icon: BluetoothKinds.of(connectedDetails.type).icon
                title: connectedDetails.name
                subtitle: "Connecté"
            }

            DeviceDetails {
                kind: BluetoothKinds.of(connectedDetails.type).label
                address: connectedDetails.address
                trusted: connectedDetails.trusted
                onTrustToggled: trusted => root.controller.setTrusted(connectedDetails.devicePath, trusted)
                onRemoveRequested: root.controller.remove(connectedDetails.devicePath)
            }
        }
    }

    SettingsCard {
        SettingsRow {
            icon: Icons.bluetooth
            title: "Bluetooth"
            subtitle: {
                if (!root.controller.serviceRunning)
                    return "Le service Bluetooth (BlueZ) ne répond pas."
                if (!root.controller.available)
                    return "Aucun adaptateur Bluetooth détecté."
                if (root.controller.powered && root.controller.discoverable)
                    return "Détectable sous le nom « " + root.controller.adapterName + " »"
                return "Nom de cet appareil : « " + root.controller.adapterName + " »"
            }

            Row {
                spacing: 12

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.controller.powered ? "Activé" : "Désactivé"
                    font.pixelSize: SettingsTheme.fontSmall
                }

                ToggleSwitch {
                    enabled: root.controller.available
                    opacity: enabled ? 1 : 0.55
                    accessibleName: "Bluetooth"
                    checked: root.controller.powered
                    onToggled: powered => root.controller.setPowered(powered)
                }
            }
        }
    }

    Label {
        visible: pairedCard.visible
        text: "Appareils appairés, non connectés"
        font.weight: Font.DemiBold
    }

    SettingsCard {
        id: pairedCard
        visible: root.controller.powered && root.controller.pairedDevices.count > 0

        Repeater {
            model: root.controller.pairedDevices
            delegate: Column {
                id: known
                required property int index
                required property string devicePath
                required property string name
                required property string type
                required property string address
                required property string operation
                required property bool trusted
                readonly property bool expanded: root.expandedPath === devicePath

                width: parent ? parent.width : 0

                SettingsRow {
                    separator: known.index > 0
                    icon: BluetoothKinds.of(known.type).icon
                    title: known.name
                    subtitle: "Appairé"

                    Row {
                        spacing: 8

                        PushButton {
                            anchors.verticalCenter: parent.verticalCenter
                            enabled: known.operation === ""
                            text: known.operation === "" ? "Connecter" : "Connexion…"
                            onClicked: root.controller.connectDevice(known.devicePath)
                        }

                        IconButton {
                            icon: known.expanded ? Icons.chevronUp : Icons.chevronDown
                            accessibleName: (known.expanded ? "Masquer les détails de " : "Détails de ")
                                            + known.name
                            onClicked: root.toggleDetails(known.devicePath)
                        }
                    }
                }

                DeviceDetails {
                    visible: known.expanded
                    kind: BluetoothKinds.of(known.type).label
                    address: known.address
                    trusted: known.trusted
                    onTrustToggled: trusted => root.controller.setTrusted(known.devicePath, trusted)
                    onRemoveRequested: root.controller.remove(known.devicePath)
                }
            }
        }
    }

    Item {
        id: nearbyTitle
        visible: root.controller.powered
        width: parent.width
        height: 34

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: "Appareils à proximité"
            font.weight: Font.DemiBold
        }

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: root.controller.scanning
            spacing: 6

            Spinner {
                anchors.verticalCenter: parent.verticalCenter
            }

            Label {
                text: "Recherche en cours"
                color: SettingsTheme.inkMuted
                font.pixelSize: SettingsTheme.fontSmall
            }
        }

        PushButton {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: !root.controller.scanning
            text: "Rechercher"
            onClicked: root.controller.search()
        }
    }

    SettingsCard {
        visible: root.controller.powered

        Repeater {
            id: nearby
            model: root.controller.nearbyDevices
            delegate: SettingsRow {
                id: found
                required property int index
                required property string devicePath
                required property string name
                required property string type
                required property string operation
                required property int strength

                separator: index > 0
                icon: BluetoothKinds.of(type).icon
                title: name
                subtitle: operation === "Pair"
                          ? "Appairage en cours…"
                          : [BluetoothKinds.of(type).label, root.strengthLabel(strength)]
                            .filter(part => part !== "").join(" · ")

                PushButton {
                    primary: found.operation !== "Pair"
                    text: found.operation === "Pair" ? "Annuler" : "Appairer"
                    onClicked: found.operation === "Pair"
                               ? root.controller.cancelPairing(found.devicePath)
                               : root.controller.pair(found.devicePath)
                }
            }
        }

        SettingsRow {
            visible: root.controller.nearbyDevices.count === 0 && root.controller.unnamedCount === 0
            separator: false
            title: "Aucun appareil détecté"
            subtitle: "Mettez l'appareil à ajouter en mode appairage."
        }

        SettingsRow {
            readonly property int hidden: root.controller.unnamedCount

            visible: hidden > 0
            separator: root.controller.nearbyDevices.count > 0
            title: ""
            subtitle: root.controller.showUnnamed
                      ? "Les appareils sans nom sont affichés."
                      : hidden > 1 ? hidden + " appareils sans nom ne sont pas affichés"
                                   : "1 appareil sans nom n'est pas affiché"

            PushButton {
                text: root.controller.showUnnamed ? "Les masquer" : "Tout afficher"
                onClicked: root.controller.showUnnamed = !root.controller.showUnnamed
            }
        }
    }
}
