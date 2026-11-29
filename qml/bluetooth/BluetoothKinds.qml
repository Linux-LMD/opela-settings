pragma Singleton
import QtQuick
import Opela.Settings

// Libellé et icône d'un appareil d'après son nom d'icône freedesktop (BlueZ, propriété Icon).
QtObject {
    readonly property var kinds: ({
        "audio-headset": { label: "Casque audio", icon: Icons.headset },
        "audio-headphones": { label: "Casque audio", icon: Icons.headset },
        "audio-card": { label: "Enceinte", icon: Icons.speaker },
        "input-mouse": { label: "Souris", icon: Icons.mouse },
        "input-tablet": { label: "Tablette graphique", icon: Icons.mouse },
        "input-keyboard": { label: "Clavier", icon: Icons.keyboard },
        "input-gaming": { label: "Manette de jeu", icon: Icons.gamepad },
        "phone": { label: "Téléphone", icon: Icons.companion },
        "computer": { label: "Ordinateur", icon: Icons.display },
        "video-display": { label: "Téléviseur", icon: Icons.television }
    })

    function of(type: string): var {
        return kinds[type] ?? { label: "Appareil Bluetooth", icon: Icons.bluetooth }
    }
}
