import QtQuick
import Opela.Settings
import Opela.Ui

// Fenêtre sans décoration : elle dessine son cadre, sa barre de titre et ses bords de redimensionnement.
AppWindow {
    id: window
    property SettingsCategory current: SettingsCatalog.byKey("appearance")
    readonly property bool maximized: visibility === Window.Maximized
    readonly property int frameRadius: maximized ? 0 : SettingsTheme.radius

    title: "Réglages"
    // Taille de la maquette, réduite sur un petit écran pour ne pas passer sous la barre des tâches.
    width: Math.min(1152, Screen.width - 96)
    height: Math.min(732, Screen.height - 160)
    minimumWidth: 760
    minimumHeight: 480
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: window.frameRadius
        color: SettingsTheme.window
        border.width: window.maximized ? 0 : 1
        border.color: SettingsTheme.windowBorder

        // Fond de la navigation : arrondi à gauche seulement.
        Rectangle {
            id: navigationBackground
            x: parent.border.width
            y: parent.border.width
            width: navigation.width
            height: parent.height - 2 * y
            radius: Math.max(0, window.frameRadius - 1)
            color: SettingsTheme.navigation

            Rectangle {
                x: parent.width - width
                width: parent.radius
                height: parent.height
                color: parent.color
            }
        }

        NavigationPane {
            id: navigation
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
            width: implicitWidth
            categories: SettingsCatalog.categories
            current: window.current
            onPicked: category => window.current = category
        }

        TitleBar {
            id: titleBar
            anchors { top: parent.top; left: navigation.right; right: parent.right; margins: 1; leftMargin: 0 }
            breadcrumb: window.title + " › " + window.current.title
        }

        Loader {
            id: page
            anchors {
                top: titleBar.bottom
                bottom: parent.bottom; bottomMargin: 1
                left: navigation.right
                right: parent.right
            }
            sourceComponent: window.current.page ?? placeholder
        }

        Binding {
            target: page.item
            property: "title"
            value: window.current.title
            when: page.item !== null
        }
    }

    ResizeHandles {
        anchors.fill: parent
    }

    Component { id: placeholder; PlaceholderPage {} }
}
