import QtQuick
import Opela.Config
import Opela.Settings

// Résolution et échelle, appliquées immédiatement par le compositeur.
SettingsPage {
    id: root

    // « 1920x1080@60000 » -> « 1920 × 1080 · 60 Hz »
    function modeLabel(mode: string): string {
        const [size, refresh] = mode.split("@")
        return size.replace("x", " × ") + " · " + Math.round(refresh / 1000) + " Hz"
    }

    SettingsCard {
        SettingsRow {
            icon: Icons.display
            title: DisplayInfo.name === "" ? "Écran inconnu" : DisplayInfo.name
            subtitle: DisplayInfo.name === "" ? "Le compositeur Opela est absent."
                                              : DisplayInfo.width + " × " + DisplayInfo.height
        }

        SettingsRow {
            icon: Icons.scale
            title: "Échelle"
            subtitle: "Taille de l'interface à l'écran."

            SegmentedControl {
                options: [1, 1.25, 1.5, 2].map(s => ({ value: s, label: s * 100 + " %" }))
                value: DesktopSettings.displayScale
                onPicked: scale => DesktopSettings.displayScale = scale
            }
        }

        SettingsRow {
            icon: Icons.resolution
            title: "Résolution"
            subtitle: DisplayInfo.modes.length > 0 ? "Définition et fréquence de l'écran."
                                                   : "Imposée par cet écran."
            stacked: DisplayInfo.modes.length > 0

            SegmentedControl {
                visible: DisplayInfo.modes.length > 0
                height: visible ? implicitHeight : 0
                options: [{ value: "", label: "Automatique" }].concat(
                             Array.from(DisplayInfo.modes, m => ({ value: m, label: root.modeLabel(m) })))
                value: DesktopSettings.displayMode
                onPicked: mode => DesktopSettings.displayMode = mode
            }
        }
    }
}
