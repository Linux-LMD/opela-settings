pragma ComponentBehavior: Bound

import Opela.Settings
import QtQuick

// Colonne de gauche : recherche et liste des catégories.
Item {
    id: root
    property list<SettingsCategory> categories
    property SettingsCategory current
    readonly property var matches: Array.from(categories).filter(c => c.matches(search.text))
    signal picked(SettingsCategory category)

    // Flèches haut / bas : passe à la catégorie voisine.
    function step(from: int, offset: int) {
        const index = Math.max(0, Math.min(matches.length - 1, from + offset))
        picked(matches[index])
        list.currentIndex = index
        list.positionViewAtIndex(index, ListView.Contain)
        list.itemAtIndex(index)?.forceActiveFocus()
    }

    implicitWidth: 250

    TextEntry {
        id: search
        x: 10
        y: 14
        width: parent.width - 20
        placeholder: "Chercher un réglage"
        leftInset: 38
        onAccepted: if (root.matches.length > 0) root.picked(root.matches[0])

        Icon {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            path: Icons.search
            color: SettingsTheme.inkMuted
        }
    }

    Shortcut {
        sequences: [StandardKey.Find]
        onActivated: search.focusInput()
    }

    Label {
        anchors { top: list.top; left: list.left; right: list.right; margins: 12 }
        visible: root.matches.length === 0
        text: "Aucun réglage trouvé."
        color: SettingsTheme.inkMuted
        font.pixelSize: SettingsTheme.fontSmall
    }

    ListView {
        id: list
        anchors {
            top: search.bottom; topMargin: 10
            bottom: parent.bottom; bottomMargin: 14
            left: parent.left; leftMargin: 10
            right: parent.right; rightMargin: 10
        }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches

        delegate: Pressable {
            id: entry
            required property int index
            required property SettingsCategory modelData
            readonly property bool current: root.current === modelData
            readonly property color ink: current ? SettingsTheme.accentInk : SettingsTheme.ink

            width: ListView.view ? ListView.view.width : 0
            height: 40
            accessibleName: modelData.title
            Accessible.selected: current
            onClicked: root.picked(modelData)
            Keys.onUpPressed: root.step(index, -1)
            Keys.onDownPressed: root.step(index, 1)

            Rectangle {
                anchors.fill: parent
                radius: SettingsTheme.controlRadius
                color: entry.current ? SettingsTheme.accent
                     : entry.hovered ? SettingsTheme.fillHover : "transparent"
            }

            Icon {
                id: glyph
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                path: entry.modelData.icon
                filledPath: entry.modelData.iconFill
                color: entry.ink
            }

            Label {
                anchors {
                    left: glyph.right; leftMargin: 12
                    right: badge.visible ? badge.left : parent.right; rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                text: entry.modelData.title
                color: entry.ink
                font.weight: entry.current ? Font.Medium : Font.Normal
            }

            Rectangle {
                id: badge
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                visible: entry.modelData.badge > 0
                width: Math.max(18, count.implicitWidth + 14)
                height: 18
                radius: 9
                color: SettingsTheme.badge

                Label {
                    id: count
                    anchors.centerIn: parent
                    text: entry.modelData.badge
                    color: SettingsTheme.accentInk
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
