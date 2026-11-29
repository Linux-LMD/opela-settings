import QtQuick
import Opela.Settings

// Demande d'appairage de BlueZ, par-dessus la page. Échap refuse ou ferme.
Rectangle {
    id: root
    required property BluetoothController controller
    readonly property var request: controller.request
    readonly property string kind: request.kind ?? ""
    readonly property bool entry: kind === "pin" || kind === "passkey"
    property bool invalid: false
    // Change à chaque nouvelle demande, mais pas quand un code affiché est seulement répété.
    readonly property string subject: kind === "" ? "" : kind + " " + request.devicePath

    function submit() {
        invalid = !controller.accept(code.text.trim())
    }

    visible: kind !== ""
    color: "#66000000"
    z: 10

    // Une nouvelle demande repart d'un champ vide ; le focus va au champ, sinon au refus pour
    // qu'une touche Entrée ne confirme rien par mégarde.
    onSubjectChanged: {
        invalid = false
        code.text = ""
        if (kind !== "")
            Qt.callLater(() => root.entry ? code.focusInput() : refusal.forceActiveFocus())
    }

    Keys.onEscapePressed: root.controller.refuse()

    // Bloque les clics et le défilement de la page.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onWheel: event => event.accepted = true
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 32)
        height: content.height + 48
        radius: SettingsTheme.radius
        color: SettingsTheme.card
        Accessible.role: Accessible.Dialog
        Accessible.name: heading.text

        Column {
            id: content
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 14

            Label {
                id: heading
                width: parent.width
                text: root.request.deviceName ?? ""
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }

            Label {
                width: parent.width
                wrapMode: Text.Wrap
                color: SettingsTheme.inkMuted
                text: ({
                    confirm: "Vérifiez que ce code est bien celui affiché sur l'appareil.",
                    authorize: "Autoriser cet appareil à s'appairer avec cet ordinateur ?",
                    service: "Autoriser cet appareil à utiliser un service de cet ordinateur ?",
                    pin: "Saisissez le code PIN de l'appareil.",
                    passkey: "Saisissez le code à six chiffres affiché sur l'appareil.",
                    display: "Saisissez ce code sur l'appareil, puis validez.",
                    abandoned: "L'appairage a été interrompu : l'appareil l'a abandonné ou le délai a expiré."
                })[root.kind] ?? ""
            }

            Label {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                text: root.request.code ?? ""
                font.pixelSize: 32
                font.weight: Font.DemiBold
                font.letterSpacing: 6
            }

            TextEntry {
                id: code
                width: parent.width
                visible: root.entry
                placeholder: root.kind === "pin" ? "Code PIN" : "Code à six chiffres"
                onAccepted: root.submit()
            }

            Label {
                visible: root.invalid
                text: "Ce code n'est pas valide."
                color: SettingsTheme.badge
                font.pixelSize: SettingsTheme.fontSmall
            }

            Row {
                anchors.right: parent.right
                spacing: 8

                PushButton {
                    id: refusal
                    text: root.kind === "abandoned" ? "Fermer"
                          : root.kind === "confirm" || root.kind === "authorize" || root.kind === "service"
                            ? "Refuser" : "Annuler"
                    onClicked: root.controller.refuse()
                }

                PushButton {
                    primary: true
                    visible: root.kind !== "display" && root.kind !== "abandoned"
                    text: root.kind === "authorize" || root.kind === "service" ? "Autoriser" : "Appairer"
                    onClicked: root.submit()
                }
            }
        }
    }
}
