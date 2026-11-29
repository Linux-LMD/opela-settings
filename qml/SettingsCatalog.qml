pragma Singleton
import QtQuick
import Opela.Settings

// Les catégories, dans l'ordre de la navigation. Ajouter une page : créer pages/XxxPage.qml
// (racine SettingsPage), la déclarer dans CMakeLists.txt, puis la référencer ici (cf. README.md).
QtObject {
    readonly property list<SettingsCategory> categories: [
        SettingsCategory {
            key: "network"
            title: "Réseau et Internet"
            icon: Icons.network
            keywords: "wifi ethernet connexion vpn adresse ip dns dhcp"
            page: Component { NetworkPage {} }
        },
        SettingsCategory {
            key: "devices"
            title: "Bluetooth et appareils"
            icon: Icons.bluetooth
            keywords: "bluetooth appairage casque souris manette clavier disposition répétition périphériques"
            page: Component { DevicesPage {} }
        },
        SettingsCategory {
            key: "display"
            title: "Affichage"
            icon: Icons.display
            keywords: "écran résolution échelle"
            page: Component { DisplayPage {} }
        },
        SettingsCategory {
            key: "appearance"
            title: "Apparence"
            icon: Icons.appearance
            iconFill: Icons.appearanceFill
            keywords: "thème couleur accent fond écran horloge barre coins texte"
            page: Component { AppearancePage {} }
        },
        SettingsCategory {
            key: "windows"
            title: "Fenêtres et bureaux"
            icon: Icons.windows
        },
        SettingsCategory {
            key: "sound"
            title: "Son"
            icon: Icons.sound
            keywords: "audio volume"
        },
        SettingsCategory {
            key: "notifications"
            title: "Notifications"
            icon: Icons.notifications
        },
        SettingsCategory {
            key: "apps"
            title: "Applications"
            icon: Icons.apps
        },
        SettingsCategory {
            key: "updates"
            title: "Mises à jour"
            icon: Icons.updates
        },
        SettingsCategory {
            key: "accounts"
            title: "Comptes"
            icon: Icons.accounts
            keywords: "utilisateurs"
        },
        SettingsCategory {
            key: "migration"
            title: "Migration de machine"
            icon: Icons.migration
            keywords: "transfert"
        },
        SettingsCategory {
            key: "companion"
            title: "Appareil compagnon"
            icon: Icons.companion
            keywords: "téléphone"
        },
        SettingsCategory {
            key: "about"
            title: "À propos"
            icon: Icons.about
            keywords: "version"
            page: Component { AboutPage {} }
        }
    ]

    function byKey(key: string): SettingsCategory {
        return Array.from(categories).find(c => c.key === key) ?? categories[0]
    }
}
