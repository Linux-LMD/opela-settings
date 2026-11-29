import QtQuick
import Opela.Config
import Opela.Settings

// Périphériques : le Bluetooth (BlueZ), puis le clavier, appliqué par le compositeur.
SettingsPage {
    id: root

    BluetoothController {
        id: bluetooth
    }

    BluetoothSection {
        id: section
        controller: bluetooth
        enabled: !dialog.visible
        onAddRequested: {
            const top = nearbyHeading.mapToItem(root.contentItem, 0, 0).y - SettingsTheme.gap
            root.contentY = Math.max(0, Math.min(top, root.contentHeight - root.height))
        }
    }

    Label {
        text: "Clavier"
        font.weight: Font.DemiBold
    }

    SettingsCard {
        enabled: !dialog.visible

        SettingsRow {
            icon: Icons.keyboard
            title: "Disposition du clavier"
            subtitle: "« Système » garde la disposition par défaut."
            stacked: true

            SegmentedControl {
                options: [
                    { value: "", label: "Système" },
                    { value: "fr", label: "Français" },
                    { value: "be", label: "Belge" },
                    { value: "ch", label: "Suisse" },
                    { value: "us", label: "Anglais (US)" },
                    { value: "gb", label: "Anglais (GB)" },
                    { value: "de", label: "Allemand" },
                    { value: "es", label: "Espagnol" },
                    { value: "it", label: "Italien" }
                ]
                value: DesktopSettings.keyboardLayout
                onPicked: layout => DesktopSettings.keyboardLayout = layout
            }
        }

        SettingsRow {
            icon: Icons.clock
            title: "Délai avant répétition"
            subtitle: "Durée d'appui avant que la touche se répète."

            SegmentedControl {
                options: [250, 400, 600, 900].map(ms => ({ value: ms, label: ms + " ms" }))
                value: DesktopSettings.repeatDelay
                onPicked: delay => DesktopSettings.repeatDelay = delay
            }
        }

        SettingsRow {
            icon: Icons.repeat
            title: "Vitesse de répétition"
            subtitle: "Cadence d'une touche maintenue."

            SegmentedControl {
                options: [
                    { value: 0, label: "Désactivée" },
                    { value: 15, label: "Lente" },
                    { value: 25, label: "Normale" },
                    { value: 40, label: "Rapide" }
                ]
                value: DesktopSettings.repeatRate
                onPicked: rate => DesktopSettings.repeatRate = rate
            }
        }

        SettingsRow {
            icon: Icons.textSize
            title: "Zone d'essai"
            subtitle: "Vérifiez la disposition et la répétition."

            TextEntry {
                placeholder: "Essayez votre clavier ici…"
            }
        }
    }

    // Fixe par-dessus la page : enfant de la zone défilante elle-même, pas de son contenu.
    PairingDialog {
        id: dialog
        parent: root
        anchors.fill: parent
        controller: bluetooth
    }
}
