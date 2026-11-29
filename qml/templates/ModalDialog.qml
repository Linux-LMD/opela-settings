import QtQuick
import Opela.Settings

// Boîte de dialogue par-dessus la page : voile, carte centrée et titre. Échap émet « dismissed ».
// La placer hors du contenu défilant (parent: la page) et désactiver la page tant qu'elle est là.
Rectangle {
    id: root
    default property alias content: column.data
    property string title
    signal dismissed()

    color: "#66000000"
    z: 10

    Keys.onEscapePressed: root.dismissed()

    // Bloque les clics et le défilement de la page.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onWheel: event => event.accepted = true
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 32)
        height: Math.min(column.height + 48, parent.height - 32)
        radius: SettingsTheme.radius
        color: SettingsTheme.card
        Accessible.role: Accessible.Dialog
        Accessible.name: root.title

        Flickable {
            anchors { fill: parent; margins: 24 }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: column.height

            Column {
                id: column
                width: parent.width
                spacing: 14

                Label {
                    width: parent.width
                    text: root.title
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
