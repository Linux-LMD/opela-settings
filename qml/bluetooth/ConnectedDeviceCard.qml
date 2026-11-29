import QtQuick
import Opela.Settings

// Tuile d'un appareil connecté.
Rectangle {
    id: root
    property string name
    property string type
    property int battery: -1
    property bool busy: false
    property bool expanded: false
    signal detailsRequested()
    signal disconnectRequested()

    implicitWidth: 196
    implicitHeight: 160
    width: implicitWidth
    height: implicitHeight
    radius: SettingsTheme.radius
    color: SettingsTheme.card
    border.width: 1
    border.color: expanded ? SettingsTheme.accent : SettingsTheme.cardBorder

    Icon {
        x: 16
        y: 16
        size: 30
        path: BluetoothKinds.of(root.type).icon
        color: SettingsTheme.inkSoft
    }

    IconButton {
        anchors { top: parent.top; right: parent.right; margins: 8 }
        icon: Icons.more
        accessibleName: "Détails de " + root.name
        onClicked: root.detailsRequested()
    }

    Label {
        x: 16
        y: 56
        width: parent.width - 32
        text: root.name
        font.weight: Font.DemiBold
    }

    Rectangle {
        x: 16
        y: 86
        width: 8
        height: 8
        radius: 4
        color: SettingsTheme.success
    }

    Label {
        x: 30
        y: 81
        text: "Connecté"
        color: SettingsTheme.inkMuted
        font.pixelSize: SettingsTheme.fontSmall
    }

    Row {
        anchors { right: parent.right; rightMargin: 16 }
        y: 81
        visible: root.battery >= 0
        spacing: 4

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            size: 16
            path: Icons.battery
            color: SettingsTheme.inkMuted
        }

        Label {
            text: root.battery + " %"
            color: SettingsTheme.inkMuted
            font.pixelSize: SettingsTheme.fontSmall
            Accessible.name: "Batterie " + text
        }
    }

    PushButton {
        x: 16
        y: parent.height - height - 14
        width: parent.width - 32
        enabled: !root.busy
        text: root.busy ? "Déconnexion…" : "Déconnecter"
        onClicked: root.disconnectRequested()
    }
}
