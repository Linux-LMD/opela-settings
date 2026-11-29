import QtQuick
import Opela.Settings

// Indicateur d'activité, animé tant qu'il est visible.
Icon {
    id: root
    size: 14
    path: Icons.spinner
    color: SettingsTheme.accent

    RotationAnimator on rotation {
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
        running: root.visible
    }
}
