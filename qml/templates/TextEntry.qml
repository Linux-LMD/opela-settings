import QtQuick
import Opela.Settings

// Champ de saisie d'une ligne.
Rectangle {
    id: root
    property alias text: input.text
    property string placeholder
    property bool secret: false         // mot de passe : caractères masqués
    property string accessibleName: placeholder
    property alias leftInset: input.anchors.leftMargin
    signal accepted()

    function focusInput() {
        input.forceActiveFocus()
    }

    implicitWidth: 320
    implicitHeight: 38
    radius: SettingsTheme.controlRadius
    color: SettingsTheme.card
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? SettingsTheme.accent : SettingsTheme.controlBorder

    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
        clip: true
        activeFocusOnTab: true
        verticalAlignment: TextInput.AlignVCenter
        color: SettingsTheme.ink
        selectionColor: SettingsTheme.accent
        selectedTextColor: SettingsTheme.accentInk
        font.family: SettingsTheme.fontFamily
        font.pixelSize: SettingsTheme.fontSmall
        Accessible.name: root.accessibleName
        Accessible.passwordEdit: root.secret
        echoMode: root.secret ? TextInput.Password : TextInput.Normal
        inputMethodHints: root.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone
        onAccepted: root.accepted()

        Label {
            anchors.fill: parent
            visible: input.text === "" && input.preeditText === ""
            verticalAlignment: Text.AlignVCenter
            text: root.placeholder
            color: SettingsTheme.inkMuted
            font: input.font
        }
    }

    // Un clic n'importe où dans le cadre place le curseur, sans empêcher la sélection.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.IBeamCursor
        onPressed: event => {
            input.forceActiveFocus()
            event.accepted = false
        }
    }
}
