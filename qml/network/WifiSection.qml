pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Wi-Fi : interrupteur, choix de la carte s'il y en a plusieurs, réseaux visibles et enregistrés.
Column {
    id: root
    required property NetworkController controller
    property string expandedKey

    function toggle(key: string) {
        expandedKey = expandedKey === key ? "" : key
    }

    function signalIcon(bars: int): string {
        return [Icons.wifi1, Icons.wifi1, Icons.wifi2, Icons.wifi3, Icons.network][bars]
               ?? Icons.network
    }

    width: parent ? parent.width : 0
    spacing: SettingsTheme.gap

    Label {
        text: "Wi-Fi"
        font.weight: Font.DemiBold
    }

    SettingsCard {
        SettingsRow {
            icon: Icons.network
            title: "Wi-Fi"
            subtitle: root.controller.wifiBlocked
                      ? "Coupé par un interrupteur matériel ou le mode avion."
                      : root.controller.wifiEnabled ? "Activé" : "Désactivé"

            ToggleSwitch {
                accessibleName: "Wi-Fi"
                enabled: !root.controller.wifiBlocked
                opacity: enabled ? 1 : 0.55
                checked: root.controller.wifiEnabled && !root.controller.wifiBlocked
                onToggled: enabled => root.controller.setWifiEnabled(enabled)
            }
        }

        SettingsRow {
            visible: root.controller.wifiAdapters.length > 1
            title: "Carte Wi-Fi"
            subtitle: "Les réseaux ci-dessous sont ceux de la carte choisie."

            SegmentedControl {
                options: root.controller.wifiAdapters
                value: root.controller.wifiAdapter
                onPicked: device => root.controller.wifiAdapter = device
            }
        }
    }

    Item {
        visible: root.controller.wifiEnabled && !root.controller.wifiBlocked
        width: parent.width
        height: 34

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: "Réseaux disponibles"
            font.weight: Font.DemiBold
        }

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8

            Spinner {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.controller.scanning
            }

            PushButton {
                text: "Actualiser"
                enabled: !root.controller.scanning
                onClicked: root.controller.scan()
            }

            PushButton {
                text: "Réseau masqué…"
                onClicked: root.controller.askHiddenNetwork()
            }
        }
    }

    SettingsCard {
        visible: root.controller.wifiEnabled && !root.controller.wifiBlocked

        Repeater {
            model: root.controller.networks
            delegate: Column {
                id: network
                required property int index
                required property string key
                required property var item
                readonly property bool expanded: root.expandedKey === key

                width: parent ? parent.width : 0

                SettingsRow {
                    separator: network.index > 0
                    icon: root.signalIcon(network.item.bars)
                    iconBackdrop: Icons.network
                    title: network.item.name
                    subtitle: network.item.status

                    Row {
                        spacing: 8

                        PushButton {
                            anchors.verticalCenter: parent.verticalCenter
                            primary: network.item.state === ""
                            text: network.item.state === "connected" ? "Déconnecter"
                                  : network.item.state === "connecting" ? "Annuler" : "Se connecter"
                            onClicked: network.item.state === ""
                                       ? root.controller.connectWifi(network.key)
                                       : root.controller.disconnectDevice(network.item.device)
                        }

                        IconButton {
                            icon: network.expanded ? Icons.chevronUp : Icons.chevronDown
                            accessibleName: (network.expanded ? "Masquer les détails de "
                                                              : "Détails de ") + network.item.name
                            onClicked: root.toggle(network.key)
                        }
                    }
                }

                // Créé à l'ouverture seulement.
                Loader {
                    width: parent.width
                    active: network.expanded
                    visible: active
                    sourceComponent: ConnectionDetails {
                        controller: root.controller
                        facts: network.item.details
                        profile: network.item.profile
                        device: network.item.device
                        autoconnect: network.item.autoconnect
                        metered: network.item.metered
                        ipEditable: network.item.profile !== ""
                    }
                }
            }
        }

        SettingsRow {
            visible: root.controller.networks.count === 0
            separator: false
            title: "Aucun réseau détecté"
            subtitle: "Approchez-vous d'un point d'accès, puis actualisez."
        }
    }

    Label {
        visible: root.controller.savedNetworks.count > 0
        text: root.controller.wifiEnabled ? "Autres réseaux enregistrés" : "Réseaux enregistrés"
        font.weight: Font.DemiBold
    }

    SettingsCard {
        visible: root.controller.savedNetworks.count > 0

        Repeater {
            model: root.controller.savedNetworks
            delegate: SettingsRow {
                id: saved
                required property int index
                required property var item

                separator: index > 0
                icon: Icons.network
                title: item.name
                subtitle: item.status

                PushButton {
                    text: "Oublier"
                    onClicked: root.controller.forget(saved.item.key)
                }
            }
        }
    }
}
