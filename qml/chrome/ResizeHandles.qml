pragma ComponentBehavior: Bound
import QtQuick

// Zones de redimensionnement sur les bords d'une fenêtre sans décoration.
Item {
    id: root
    readonly property int grip: 6

    visible: Window.visibility !== Window.Maximized

    Repeater {
        model: [Qt.TopEdge, Qt.BottomEdge, Qt.LeftEdge, Qt.RightEdge,
                Qt.TopEdge | Qt.LeftEdge, Qt.TopEdge | Qt.RightEdge,
                Qt.BottomEdge | Qt.LeftEdge, Qt.BottomEdge | Qt.RightEdge]

        delegate: MouseArea {
            required property int modelData
            readonly property bool atLeft: modelData & Qt.LeftEdge
            readonly property bool atRight: modelData & Qt.RightEdge
            readonly property bool atTop: modelData & Qt.TopEdge
            readonly property bool atBottom: modelData & Qt.BottomEdge
            readonly property bool horizontal: atLeft || atRight
            readonly property bool vertical: atTop || atBottom

            x: atRight ? root.width - width : atLeft ? 0 : root.grip
            y: atBottom ? root.height - height : atTop ? 0 : root.grip
            width: horizontal ? root.grip : root.width - 2 * root.grip
            height: vertical ? root.grip : root.height - 2 * root.grip
            cursorShape: !vertical ? Qt.SizeHorCursor
                       : !horizontal ? Qt.SizeVerCursor
                       : atLeft === atTop ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: Window.window.startSystemResize(modelData)
        }
    }
}
