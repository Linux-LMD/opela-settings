pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Réseau et Internet (NetworkManager) : état, ports Ethernet, Wi-Fi et VPN.
SettingsPage {
    id: root

    // Une erreur s'affiche en haut de la page : la montrer.
    function showTop() {
        contentY = 0
    }

    NetworkController {
        id: network
        onErrorChanged: if (error !== "") root.showTop()
    }

    Column {
        width: parent.width
        spacing: SettingsTheme.gap
        enabled: !dialog.visible

        SettingsCard {
            visible: network.error !== ""

            SettingsRow {
                icon: Icons.about
                title: "Un problème est survenu"
                subtitle: network.error

                PushButton {
                    text: "Fermer"
                    onClicked: network.clearError()
                }
            }
        }

        SettingsCard {
            SettingsRow {
                icon: Icons.globe
                title: {
                    if (!network.serviceRunning || !network.networkingEnabled)
                        return "Réseau indisponible"
                    return network.primary === "" ? "Non connecté" : "Connecté : " + network.primary
                }
                subtitle: {
                    if (!network.serviceRunning)
                        return "NetworkManager ne répond pas."
                    if (!network.networkingEnabled)
                        return "La gestion du réseau est désactivée."
                    return ({
                        full: "Accès à Internet.",
                        portal: "Ce réseau demande de vous identifier sur sa page de connexion.",
                        limited: "Réseau local uniquement : pas d'accès à Internet.",
                        none: "Aucun réseau."
                    })[network.connectivity] ?? ""
                }

                PushButton {
                    visible: network.serviceRunning && !network.networkingEnabled
                    primary: true
                    text: "Activer"
                    onClicked: network.setNetworkingEnabled(true)
                }
            }
        }

        Label {
            visible: network.ethernet.count > 0
            text: "Ethernet"
            font.weight: Font.DemiBold
        }

        Repeater {
            model: network.ethernet
            delegate: EthernetCard {
                required property var item
                controller: network
                port: item
            }
        }

        WifiSection {
            visible: network.wifiPresent
            controller: network
        }

        Label {
            visible: network.vpns.count > 0
            text: "VPN"
            font.weight: Font.DemiBold
        }

        SettingsCard {
            visible: network.vpns.count > 0

            Repeater {
                model: network.vpns
                delegate: SettingsRow {
                    id: vpn
                    required property int index
                    required property var item

                    separator: index > 0
                    icon: Icons.shield
                    title: item.name
                    subtitle: item.status

                    Row {
                        spacing: 12

                        ToggleSwitch {
                            accessibleName: "VPN " + vpn.item.name
                            checked: vpn.item.state !== ""
                            onToggled: active => network.setVpnActive(vpn.item.key, active)
                        }

                        PushButton {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Supprimer"
                            onClicked: network.forget(vpn.item.key)
                        }
                    }
                }
            }
        }
    }

    // Fixe par-dessus la page : enfant de la zone défilante elle-même, pas de son contenu.
    NetworkDialog {
        id: dialog
        parent: root
        anchors.fill: parent
        controller: network
    }
}
