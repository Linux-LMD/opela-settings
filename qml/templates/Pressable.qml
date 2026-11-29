import QtQuick
import Opela.Settings

// Base de tous les éléments cliquables : souris, clavier (Tab, Espace, Entrée), accessibilité
// et anneau de focus. Les enfants déclarés par l'appelant dessinent l'apparence.
Item {
    id: root
    property string accessibleName
    property int focusRadius: SettingsTheme.controlRadius
    readonly property alias hovered: mouse.containsMouse
    signal clicked()

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    Accessible.focusable: true
    Accessible.onPressAction: root.clicked()

    Keys.onPressed: event => {
        if (!event.isAutoRepeat && [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key)) {
            root.clicked()
            event.accepted = true
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }

    // La souris ne donne pas le focus : l'anneau n'apparaît qu'à la navigation au clavier.
    Rectangle {
        anchors.fill: parent
        z: 1
        visible: root.activeFocus
        color: "transparent"
        radius: root.focusRadius
        border.width: 2
        border.color: SettingsTheme.ink
    }
}
