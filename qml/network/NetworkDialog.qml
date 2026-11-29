import QtQuick
import Opela.Settings

// Saisie demandée pour rejoindre un réseau : mot de passe, compte d'entreprise ou réseau masqué.
ModalDialog {
    id: root
    required property NetworkController controller
    readonly property var prompt: controller.prompt
    readonly property string kind: prompt.kind ?? ""
    readonly property bool hidden: kind === "hidden"
    readonly property bool enterprise: kind === "enterprise"
    readonly property bool needsPassword: !hidden || security !== "open"
    property string security: "wpa"     // réseau masqué seulement
    property string method: "peap"
    property bool revealed: false
    property string problem

    function focusFirstField() {
        if (kind !== "")
            (hidden ? ssid : enterprise ? identity : password).focusInput()
    }

    function submit() {
        problem = controller.submit({
            ssid: ssid.text,
            security: security,
            method: method,
            identity: identity.text,
            domain: domain.text,
            password: password.text
        })
    }

    visible: kind !== ""
    title: prompt.title ?? ""
    onDismissed: controller.cancelPrompt()

    // Chaque demande repart de champs vides.
    onPromptChanged: {
        ssid.text = ""
        identity.text = ""
        domain.text = ""
        password.text = ""
        security = "wpa"
        method = "peap"
        revealed = false
        problem = ""
        // « kind » et la visibilité ne sont peut-être pas encore à jour : agir ensuite.
        Qt.callLater(root.focusFirstField)
    }

    Label {
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        text: root.prompt.message ?? ""
        color: SettingsTheme.badge
        font.pixelSize: SettingsTheme.fontSmall
    }

    LabeledEntry {
        id: ssid
        width: parent.width
        visible: root.hidden
        label: "Nom du réseau (SSID)"
        onAccepted: root.submit()
    }

    SegmentedControl {
        visible: root.hidden
        options: [
            { value: "open", label: "Ouvert" },
            { value: "wpa", label: "WPA / WPA2" },
            { value: "sae", label: "WPA3" }
        ]
        value: root.security
        onPicked: security => root.security = security
    }

    SegmentedControl {
        visible: root.enterprise
        options: [{ value: "peap", label: "PEAP" }, { value: "ttls", label: "TTLS" }]
        value: root.method
        onPicked: method => root.method = method
    }

    LabeledEntry {
        id: identity
        width: parent.width
        visible: root.enterprise
        label: "Identifiant"
        onAccepted: root.submit()
    }

    LabeledEntry {
        id: password
        width: parent.width
        visible: root.needsPassword
        label: "Mot de passe"
        secret: !root.revealed
        onAccepted: root.submit()
    }

    CheckOption {
        visible: root.needsPassword
        text: "Afficher le mot de passe"
        checked: root.revealed
        onToggled: revealed => root.revealed = revealed
    }

    LabeledEntry {
        id: domain
        width: parent.width
        visible: root.enterprise
        label: "Domaine du serveur (recommandé)"
        placeholder: "exemple.fr"
        onAccepted: root.submit()
    }

    Label {
        width: parent.width
        visible: root.problem !== ""
        wrapMode: Text.Wrap
        text: root.problem
        color: SettingsTheme.badge
        font.pixelSize: SettingsTheme.fontSmall
    }

    Row {
        anchors.right: parent.right
        spacing: 8

        PushButton {
            text: "Annuler"
            onClicked: root.controller.cancelPrompt()
        }

        PushButton {
            primary: true
            text: "Se connecter"
            onClicked: root.submit()
        }
    }
}
