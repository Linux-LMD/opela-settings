import QtQuick
import Opela.Settings

// Réglages d'une famille d'adresses (« ipv4 » ou « ipv6 ») dans l'éditeur IP.
Column {
    id: root
    required property string family
    required property string title
    required property var initial       // voir NetworkController.ipForm()
    property string method: initial[family + "Method"]
    readonly property bool manual: method === "manual"
    readonly property real fieldWidth: Math.min(260, width)

    // Entrées du formulaire de cette famille.
    function values(): var {
        return {
            [family + "Method"]: method,
            [family + "Address"]: address.text,
            [family + "Prefix"]: prefix.text,
            [family + "Gateway"]: gateway.text,
            [family + "Dns"]: dns.text
        }
    }

    width: parent ? parent.width : 0
    spacing: 10

    Label {
        text: root.title
        font.weight: Font.DemiBold
    }

    SegmentedControl {
        options: [
            { value: "auto", label: "Automatique" },
            { value: "manual", label: "Manuel" },
            { value: "disabled", label: "Désactivé" }
        ]
        value: root.method
        onPicked: method => root.method = method
    }

    Flow {
        visible: root.manual
        width: parent.width
        spacing: 12

        LabeledEntry {
            id: address
            width: root.fieldWidth
            label: "Adresse " + root.title
            placeholder: root.family === "ipv4" ? "192.168.1.20" : "fd00::20"
            text: root.initial[root.family + "Address"]
        }

        LabeledEntry {
            id: prefix
            width: Math.min(180, root.width)
            label: root.family === "ipv4" ? "Préfixe ou masque" : "Longueur du préfixe"
            text: root.initial[root.family + "Prefix"]
        }

        LabeledEntry {
            id: gateway
            width: root.fieldWidth
            label: "Passerelle " + root.title
            placeholder: "Facultative"
            text: root.initial[root.family + "Gateway"]
        }
    }

    LabeledEntry {
        id: dns
        visible: root.method === "auto" || root.manual
        width: Math.min(532, parent.width)
        label: "Serveurs DNS " + root.title
        placeholder: root.manual ? "Séparés par des virgules" : "Vide : ceux fournis par le réseau"
        text: root.initial[root.family + "Dns"]
    }
}
