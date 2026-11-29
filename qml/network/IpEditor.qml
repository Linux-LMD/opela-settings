pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Configuration IPv4 et IPv6 d'un profil. Les saisies ne sont enregistrées qu'avec « Appliquer ».
Column {
    id: root
    required property NetworkController controller
    required property string profile    // vide : port sans profil
    required property string device     // vide : réseau absent
    property string problem
    // Lu une fois à l'ouverture : les actualisations n'écrasent pas la saisie.
    property var initial
    signal closed()

    Component.onCompleted: initial = controller.ipForm(profile)

    width: parent ? parent.width : 0
    spacing: 18

    Loader {
        width: parent.width
        active: root.initial !== undefined
        sourceComponent: Column {
            id: fields
            spacing: 18

            IpFamilyFields {
                id: ipv4
                family: "ipv4"
                title: "IPv4"
                initial: root.initial
            }

            IpFamilyFields {
                id: ipv6
                family: "ipv6"
                title: "IPv6"
                initial: root.initial
            }

            Label {
                visible: root.problem !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: root.problem
                color: SettingsTheme.badge
                font.pixelSize: SettingsTheme.fontSmall
            }

            Row {
                spacing: 8

                PushButton {
                    primary: true
                    text: "Appliquer"
                    onClicked: {
                        const form = Object.assign(ipv4.values(), ipv6.values())
                        root.problem = root.controller.applyIp(root.profile, root.device, form)
                        if (root.problem === "")
                            root.closed()
                    }
                }

                PushButton {
                    text: "Annuler"
                    onClicked: root.closed()
                }
            }
        }
    }
}
