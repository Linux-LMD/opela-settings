pragma ComponentBehavior: Bound
import QtQuick
import Opela.Settings

// Volet d'un port ou d'un réseau : informations, options de son profil et configuration IP.
Column {
    id: root
    required property NetworkController controller
    property var facts: []
    property string profile
    property string device
    property bool autoconnect: true
    property bool metered: false
    property bool ipEditable: false
    property string forgetLabel: "Oublier ce réseau"
    property bool editing: false

    width: parent ? parent.width : 0
    spacing: 14
    bottomPadding: 16

    Rectangle {
        width: parent.width
        height: 1
        color: SettingsTheme.divider
    }

    FactList {
        visible: root.facts.length > 0
        facts: root.facts
    }

    Flow {
        width: parent.width
        spacing: 16
        visible: root.profile !== "" || root.ipEditable

        CheckOption {
            visible: root.profile !== ""
            text: "Connexion automatique"
            checked: root.autoconnect
            onToggled: enabled => root.controller.setAutoconnect(root.profile, enabled)
        }

        CheckOption {
            visible: root.profile !== ""
            text: "Connexion limitée (données comptées)"
            checked: root.metered
            onToggled: metered => root.controller.setMetered(root.profile, metered)
        }

        PushButton {
            visible: root.ipEditable && !root.editing
            text: "Configuration IP…"
            onClicked: root.editing = true
        }

        PushButton {
            visible: root.profile !== ""
            text: root.forgetLabel
            onClicked: root.controller.forget(root.profile)
        }
    }

    Loader {
        width: parent.width
        active: root.editing
        visible: active
        sourceComponent: IpEditor {
            controller: root.controller
            profile: root.profile
            device: root.device
            onClosed: root.editing = false
        }
    }
}
