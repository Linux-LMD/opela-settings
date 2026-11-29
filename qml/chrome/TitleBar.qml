import QtQuick
import Opela.Settings

// Barre de titre de la fenêtre sans décoration : fil d'Ariane, déplacement et boutons.
Item {
    id: root
    property string breadcrumb
    readonly property bool maximized: Window.visibility === Window.Maximized

    function toggleMaximized() {
        if (maximized)
            Window.window.showNormal()
        else
            Window.window.showMaximized()
    }

    implicitHeight: 44

    Label {
        anchors {
            left: parent.left; leftMargin: SettingsTheme.pageMargin
            right: buttons.left
            verticalCenter: parent.verticalCenter
        }
        text: root.breadcrumb
        color: SettingsTheme.inkMuted
        font.pixelSize: SettingsTheme.fontSmall
    }

    // Zone de déplacement. Elle s'arrête avant les boutons : ces gestionnaires annuleraient leurs clics.
    Item {
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left; right: buttons.left }

        DragHandler {
            target: null
            onActiveChanged: if (active) root.Window.window.startSystemMove()
        }

        TapHandler {
            onDoubleTapped: root.toggleMaximized()
        }
    }

    Row {
        id: buttons
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }

        // Le compositeur Opela ne sait pas encore réduire une fenêtre.
        WindowButton {
            enabled: false
            icon: Icons.minimize
            accessibleName: "Réduire (indisponible)"
        }

        WindowButton {
            icon: Icons.maximize
            accessibleName: root.maximized ? "Restaurer" : "Agrandir"
            onClicked: root.toggleMaximized()
        }

        WindowButton {
            icon: Icons.close
            accessibleName: "Fermer"
            onClicked: root.Window.window.close()
        }
    }
}
