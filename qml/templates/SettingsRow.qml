import QtQuick
import Opela.Settings

// Une ligne de réglage : icône, titre, explication, et un contrôle (un seul enfant).
// Le contrôle est à droite ; il passe dessous si « stacked » ou si la place manque.
Item {
    id: root
    property string icon
    property string iconBackdrop       // tracé pâle sous l'icône (jauge non remplie)
    property string title
    property string subtitle
    property bool stacked: false
    // Trait au-dessus de la ligne ; à préciser quand la ligne est enveloppée dans un autre élément.
    property bool separator: y > 0
    default property alias control: slot.data

    readonly property Item controlItem: slot.children.length > 0 ? slot.children[0] : null
    readonly property real controlWidth: controlItem ? controlItem.implicitWidth : 0
    readonly property real controlHeight: controlItem ? controlItem.height : 0
    // 264 : largeur minimale laissée au libellé.
    readonly property bool wrapped: stacked || controlWidth > width - 264

    width: parent ? parent.width : 0
    implicitHeight: wrapped ? heading.height + (controlHeight > 0 ? controlHeight + 44 : 32)
                            : Math.max(68, heading.height + 28, controlHeight + 24)

    // Séparateur, sauf au-dessus de la première ligne de la carte.
    Rectangle {
        visible: root.separator
        width: parent.width
        height: 1
        color: SettingsTheme.divider
    }

    Row {
        id: heading
        y: root.wrapped ? 16 : Math.round((root.height - height) / 2)
        width: root.wrapped ? root.width : root.width - root.controlWidth - 24
        spacing: 14

        Rectangle {
            id: tile
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: SettingsTheme.controlRadius
            color: SettingsTheme.fill

            Icon {
                visible: root.iconBackdrop !== ""
                anchors.centerIn: parent
                path: root.iconBackdrop
                color: SettingsTheme.controlBorder
            }

            Icon {
                anchors.centerIn: parent
                path: root.icon
                color: SettingsTheme.inkSoft
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: heading.width - (tile.visible ? tile.width + heading.spacing : 0)
            spacing: 2

            Label {
                width: parent.width
                visible: text !== ""
                text: root.title
                font.weight: Font.Medium
                wrapMode: Text.Wrap
            }

            Label {
                width: parent.width
                visible: text !== ""
                text: root.subtitle
                color: SettingsTheme.inkMuted
                font.pixelSize: SettingsTheme.fontSmall
                wrapMode: Text.Wrap
            }
        }
    }

    Item {
        id: slot
        x: root.wrapped ? 0 : root.width - width
        y: root.wrapped ? heading.y + heading.height + 12 : Math.round((root.height - height) / 2)
        width: root.wrapped ? root.width : root.controlWidth
        height: root.controlHeight
    }
}
