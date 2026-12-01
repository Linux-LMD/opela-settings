import QtQuick
import Opela.Config
import Opela.Settings

SettingsPage {
    SettingsCard {
        SettingsRow {
            icon: Icons.theme
            title: "Thème"
            subtitle: "Du bureau et de la barre. Auto : clair de 7 h à 19 h."

            ThemePicker {
                value: DesktopSettings.themeMode
                onPicked: mode => DesktopSettings.themeMode = mode
            }
        }
    }

    SettingsCard {
        SettingsRow {
            icon: Icons.accent
            title: "Couleur d'accent"
            subtitle: "Boutons, sélection et indicateurs."

            Row {
                spacing: 12

                ColorSwatches {
                    options: SettingsTheme.accents
                    value: DesktopSettings.accent
                    onPicked: key => DesktopSettings.accent = key
                }

                // Échantillon, non cliquable.
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: sample.implicitWidth + 32
                    height: 34
                    radius: SettingsTheme.controlRadius
                    color: SettingsTheme.accent

                    Label {
                        id: sample
                        anchors.centerIn: parent
                        text: "Aperçu"
                        color: SettingsTheme.accentInk
                        font.pixelSize: SettingsTheme.fontSmall
                        font.weight: Font.Medium
                    }
                }
            }
        }

        SettingsRow {
            icon: Icons.taskbar
            title: "Position de la barre des tâches"
            subtitle: "Bord de l'écran où se place la barre."

            SegmentedControl {
                options: [{ value: DesktopSettings.BOTTOM, label: "Bas" },
                          { value: DesktopSettings.TOP, label: "Haut" },
                          { value: DesktopSettings.LEFT, label: "Gauche" },
                          { value: DesktopSettings.RIGHT, label: "Droite" }]
                value: DesktopSettings.panelEdge
                onPicked: edge => DesktopSettings.panelEdge = edge
            }
        }

        SettingsRow {
            icon: Icons.taskbar
            title: "Alignement de la barre des tâches"
            subtitle: "Position des icônes d'applications."

            SegmentedControl {
                readonly property bool vertical: DesktopSettings.panelEdge === DesktopSettings.LEFT
                                                 || DesktopSettings.panelEdge === DesktopSettings.RIGHT
                options: [{ value: "left", label: vertical ? "Haut" : "Gauche" }, { value: "center", label: "Centre" }]
                value: DesktopSettings.taskbarAlignment
                onPicked: alignment => DesktopSettings.taskbarAlignment = alignment
            }
        }

        SettingsRow {
            icon: Icons.floating
            title: "Barre flottante"
            subtitle: "Détachée des bords de l'écran, coins arrondis."

            ToggleSwitch {
                accessibleName: "Barre flottante"
                checked: DesktopSettings.floatingPanel
                onToggled: floating => DesktopSettings.floatingPanel = floating
            }
        }

        SettingsRow {
            icon: Icons.corners
            title: "Arrondi des coins"
            subtitle: "Fenêtres, menus et champs."

            ValueSlider {
                accessibleName: "Arrondi des coins"
                from: 0
                to: 20
                suffix: " px"
                value: DesktopSettings.cornerRadius
                onCommitted: radius => DesktopSettings.cornerRadius = radius
            }
        }

        SettingsRow {
            icon: Icons.textSize
            title: "Taille du texte"
            subtitle: "S'applique à toutes les applications."

            SegmentedControl {
                options: [
                    { value: "small", label: "Petit" },
                    { value: "normal", label: "Normal" },
                    { value: "large", label: "Grand" },
                    { value: "xlarge", label: "Très grand" }
                ]
                value: DesktopSettings.textSize
                onPicked: size => DesktopSettings.textSize = size
            }
        }
    }

    SettingsCard {
        SettingsRow {
            icon: Icons.wallpaper
            title: "Fond d'écran"
            subtitle: "Appliqué immédiatement au bureau."
            stacked: true

            WallpaperPicker {
                value: DesktopSettings.wallpaper
                onPicked: key => DesktopSettings.wallpaper = key
            }
        }

        SettingsRow {
            icon: Icons.clock
            title: "Secondes dans l'horloge"
            subtitle: "Affichées dans la barre des tâches."

            ToggleSwitch {
                accessibleName: "Secondes dans l'horloge"
                checked: DesktopSettings.clockSeconds
                onToggled: enabled => DesktopSettings.clockSeconds = enabled
            }
        }
    }
}
