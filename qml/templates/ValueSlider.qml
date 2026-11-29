import QtQuick
import Opela.Settings

// Curseur entier. « committed » n'est émis qu'au relâchement (ou à chaque appui sur une flèche),
// pour ne pas réécrire le fichier de réglages pendant le glissement.
Row {
    id: root
    property int from: 0
    property int to: 100
    property int value: 0
    property string suffix
    property string accessibleName
    readonly property int shownValue: mouse.pressed ? mouse.draft : value
    signal committed(int value)

    function bounded(candidate: int): int {
        return Math.max(from, Math.min(to, candidate))
    }

    spacing: 14

    Item {
        id: track
        readonly property real position: (root.shownValue - root.from) / Math.max(1, root.to - root.from)

        width: 220
        height: 44
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: root.accessibleName
        Accessible.focusable: true
        Accessible.onIncreaseAction: root.committed(root.bounded(root.value + 1))
        Accessible.onDecreaseAction: root.committed(root.bounded(root.value - 1))
        Keys.onLeftPressed: root.committed(root.bounded(root.value - 1))
        Keys.onRightPressed: root.committed(root.bounded(root.value + 1))

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: SettingsTheme.fillHover

            Rectangle {
                width: track.position * parent.width
                height: parent.height
                radius: 2
                color: SettingsTheme.accent
            }
        }

        Rectangle {
            x: track.position * (parent.width - width)
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: 9
            color: SettingsTheme.accent
            border.width: track.activeFocus ? 2 : 0
            border.color: SettingsTheme.ink
        }

        MouseArea {
            id: mouse
            property int draft: 0

            function follow(x: real) {
                const ratio = (x - 9) / (width - 18)
                draft = root.bounded(Math.round(root.from + ratio * (root.to - root.from)))
            }

            anchors.fill: parent
            preventStealing: true   // la page ne doit pas défiler pendant le glissement
            onPressed: event => follow(event.x)
            onPositionChanged: event => follow(event.x)
            onReleased: root.committed(draft)
        }
    }

    Label {
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        text: root.shownValue + root.suffix
        color: SettingsTheme.inkMuted
        font.pixelSize: SettingsTheme.fontSmall
    }
}
