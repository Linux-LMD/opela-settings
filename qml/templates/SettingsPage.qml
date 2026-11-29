import QtQuick
import Opela.Settings

// Gabarit d'une page : titre, puis cartes empilées, le tout défilant. Le titre vient du catalogue.
Flickable {
    id: root
    property string title
    default property alias content: body.data
    // Suit le focus clavier pour garder l'élément courant visible.
    readonly property Item focusedItem: Window.activeFocusItem

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: column.height + 28

    onFocusedItemChanged: {
        let ancestor = focusedItem
        while (ancestor && ancestor !== contentItem)
            ancestor = ancestor.parent
        if (!ancestor)
            return
        const top = focusedItem.mapToItem(contentItem, 0, 0).y
        const bottom = top + focusedItem.height
        if (top < contentY)
            contentY = Math.max(0, top - SettingsTheme.gap)
        else if (bottom > contentY + height)
            contentY = bottom - height + SettingsTheme.gap
    }

    Column {
        id: column
        x: SettingsTheme.pageMargin
        y: 4
        width: root.width - 2 * SettingsTheme.pageMargin
        spacing: SettingsTheme.gap

        Label {
            width: parent.width
            text: root.title
            font.pixelSize: SettingsTheme.fontTitle
            font.weight: Font.Bold
            font.letterSpacing: -0.5
        }

        Column {
            id: body
            width: parent.width
            spacing: SettingsTheme.gap
        }
    }
}
