# Réglages

| Dossier | Contenu |
|---|---|
| `qml/Main.qml` | fenêtre : navigation, barre de titre, page courante |
| `qml/SettingsCatalog.qml` | liste des catégories (ordre, titre, icône, mots-clés, page) |
| `qml/pages/` | une page par catégorie |
| `qml/bluetooth/` | composants de la page « Bluetooth et appareils » |
| `qml/network/` | composants de la page « Réseau et Internet » |
| `src/` | contrôleurs Bluetooth (sur `libs/opela/agents`) et réseau (sur `libs/opela/network`), et leurs listes |
| `qml/templates/` | briques réutilisables, jetons de design (`SettingsTheme`) et icônes (`Icons`) |
| `qml/chrome/` | cadre de la fenêtre sans décoration |

## Ajouter une page

1. Créer `qml/pages/SonPage.qml` :
```qml
import QtQuick
import Opela.Settings

SettingsPage {
    SettingsCard {
        SettingsRow {
            icon: Icons.sound
            title: "Muet"
            subtitle: "Coupe tous les sons."

            ToggleSwitch {
                accessibleName: "Muet"
                checked: false                  // lier à un réglage de DesktopSettings
                onToggled: value => {}          // puis l'enregistrer ici
            }
        }
    }
}
```
2. Ajouter `qml/pages/SonPage.qml` à `CMakeLists.txt`.
3. Dans `SettingsCatalog.qml`, ajouter `page: Component { SonPage {} }` à la catégorie (le titre vient de là).

## Essayer le Bluetooth sans matériel
`just vm-bluetooth` remplace BlueZ dans la VM par un simulateur (`scripts/bluetooth/sim.py`) : ouvrir
ensuite la page « Bluetooth et appareils ». Les appareils de départ sont dans
`scripts/bluetooth/devices.toml` ; `help` liste les commandes (créer un appareil, demande entrante,
erreurs, retrait de l'adaptateur…). Il ne teste pas la pile BlueZ réelle.

## Essayer le réseau dans la VM
La VM a deux ports Ethernet d'essai, gérés par NetworkManager ; l'interface SSH lui est interdite et
apparaît « Non géré par NetworkManager ». Le câble d'un port ne se débranche pas depuis la VM, et il
n'y a pas de Wi-Fi.

## Briques

| Composant | Usage | Signal |
|---|---|---|
| `SettingsPage` | page défilante avec titre ; contient des cartes | |
| `SettingsCard` | carte ; contient des lignes | |
| `SettingsRow` | `icon`, `title`, `subtitle`, `stacked`, et **un seul** contrôle | |
| `ToggleSwitch` | `checked` | `toggled(bool)` |
| `SegmentedControl` | `options: [{ value, label }]`, `value` | `picked(value)` |
| `ColorSwatches` | `options: [{ key, label, color }]`, `value` | `picked(key)` |
| `PushButton` | `text`, `primary` | `clicked()` |
| `IconButton` | `icon`, `accessibleName` | `clicked()` |
| `CheckOption` | `text`, `checked` | `toggled(bool)` |
| `Spinner` | indicateur d'activité | |
| `LabeledEntry` | `label`, `text`, `placeholder`, `secret` | `accepted()` |
| `FactList` | `facts: [{ label, value }]` | |
| `ModalDialog` | `title` ; contient le contenu | `dismissed()` |
| `ValueSlider` | `from`, `to`, `value`, `suffix` | `committed(int)` |
| `TextEntry` | `text`, `placeholder` | `accepted()` |
| `Pressable` | base d'un nouveau contrôle cliquable (souris, clavier, accessibilité) | `clicked()` |

Un contrôle affiche la valeur qu'on lui donne et signale les demandes de changement : il ne la modifie pas lui-même.

## Persister un réglage
Ajouter la propriété dans `libs/opela/config/desktop_settings.{hpp,cpp}`, puis la lier comme dans
`AppearancePage.qml`.

| Réglage d'apparence | Appliqué par |
|---|---|
| Thème, couleur d'accent | shell (`apps/shell/qml/ShellAppearance.qml`) ; l'accent aussi dans Réglages |
| Alignement et barre flottante | shell (`PanelWindow.qml`, `MenuWindow.qml`) |
| Arrondi des coins | Réglages seulement |
| Taille du texte | enregistré, pas encore appliqué |
