import QtQuick
import QtQuick.Shapes
import Opela.Settings

// Icône au trait, à partir d'un tracé SVG sur une grille 24 × 24 (cf. Icons).
Shape {
    id: root
    property string path
    property string filledPath     // partie pleine facultative
    property color color: SettingsTheme.ink
    property real size: 18
    readonly property real ratio: size / 24

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    layer.enabled: true
    layer.samples: 4

    ShapePath {
        scale: Qt.size(root.ratio, root.ratio)
        strokeColor: root.color
        strokeWidth: 1.8 * root.ratio
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: root.path }
    }

    ShapePath {
        scale: Qt.size(root.ratio, root.ratio)
        strokeColor: "transparent"
        strokeWidth: -1
        fillColor: root.color
        PathSvg { path: root.filledPath }
    }
}
