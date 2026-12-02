# Paramètres

Application Paramètres d'Opela, en Rust et Slint (crate `opela-settings`). Elle écrit
`~/.config/opela/desktop.ini` (`opela::settings`) ; le shell et le compositeur le relisent.

| Chemin | Contenu |
|---|---|
| `ui/main.slint` | fenêtre sans décoration : navigation, barre de titre, page courante |
| `ui/catalog.slint` | catégories de la navigation (ordre, titre, icône, mots-clés) |
| `ui/pages/` | une page par catégorie |
| `ui/chrome/` | barre de titre et panneau de navigation |
| `ui/*.slint` | briques réutilisables (voir ci-dessous), `settings-theme.slint` (jetons), `icons.slint` |
| `ui/network_section.slint`, `ui/bluetooth_section.slint` | sections réseau et Bluetooth (placeholders « À venir ») |
| `ui/desktop-state.slint` | réglages de `desktop.ini` vus par l'interface (propriétés et rappels `set-*`) |
| `src/preferences.rs` | une action de l'utilisateur donne une clé et une valeur de `desktop.ini` |
| `src/catalog.rs` | recherche (sans casse ni accents) et flèches dans la navigation |
| `src/network.rs`, `src/bluetooth.rs` | `attach(&MainWindow)` : branchement des sections (à écrire) |
| `qml/network/`, `qml/bluetooth/`, `src/*.cpp` | ancien code Qt des sections réseau et Bluetooth, spécification de leur portage |

## Ajouter une page
1. Créer `ui/pages/son-page.slint` (racine `SettingsPage`, enfants : `SettingsCard` de `SettingsRow`).
2. L'importer dans `ui/main.slint` et ajouter `if root.current-key == "sound": SonPage { ... }`
   (et exclure la clé de la page « Bientôt disponible »).
3. La catégorie existe déjà dans `ui/catalog.slint`, sinon l'y ajouter.

Un réglage de `desktop.ini` : ajouter la propriété et le rappel dans `desktop-state.slint`, une variante
dans `Change` (`src/preferences.rs`), le lien dans `bind_preferences` et `apply_settings` (`src/main.rs`).

## Briques
Chaque fichier décrit ses propriétés et rappels dans son commentaire de tête. Un contrôle affiche la
valeur qu'on lui donne et signale les demandes de changement : il ne la modifie pas lui-même.

`SettingsPage`, `SettingsCard`, `SettingsRow`, `ToggleSwitch`, `SegmentedControl`, `ColorSwatches`,
`ThemePicker`, `WallpaperPicker`, `ValueSlider`, `PushButton`, `IconButton`, `CheckOption`, `Spinner`,
`TextEntry`, `LabeledEntry`, `FactList`, `ModalDialog`, `Pressable`, `Icon` (tracés de `Icons`), `Label`.

## Contrôle visuel
`OPELA_SNAPSHOT_DIR=/tmp/captures cargo test -p opela-settings snapshot -- --ignored` écrit une image
PPM par page, en clair et en sombre.

## Reste à porter
Les sections réseau et Bluetooth (voir `network_section.slint`, `bluetooth_section.slint`). Le
`CMakeLists.txt` et `src/main.cpp` ne servent plus qu'à elles et ne compilent plus seuls : à supprimer
avec le reste du C++.
