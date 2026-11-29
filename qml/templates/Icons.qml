pragma Singleton
import QtQuick

// Tracés SVG (grille 24 × 24) à donner à Icon.path. Ajouter une icône = ajouter une ligne.
QtObject {
    // Catégories
    readonly property string network: "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0"
    readonly property string bluetooth: "M7 7l10 10-5 4V3l5 4L7 17"
    readonly property string display: "M5 4h14a2 2 0 0 1 2 2v8a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-8a2 2 0 0 1 2 -2zM9 20h6M12 16v4"
    readonly property string appearance: "M4 12a8 8 0 1 0 16 0a8 8 0 1 0 -16 0z"
    readonly property string appearanceFill: "M12 4a8 8 0 0 1 0 16z"
    readonly property string windows: "M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-10a2 2 0 0 1 2 -2zM3 9h18"
    readonly property string sound: "M4 10v4h3.5L12 18V6L7.5 10zM15.5 9a4.5 4.5 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11"
    readonly property string notifications: "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21h4"
    readonly property string apps: "M5.5 4h3.0a1.5 1.5 0 0 1 1.5 1.5v3.0a1.5 1.5 0 0 1 -1.5 1.5h-3.0a1.5 1.5 0 0 1 -1.5 -1.5v-3.0a1.5 1.5 0 0 1 1.5 -1.5zM15.5 4h3.0a1.5 1.5 0 0 1 1.5 1.5v3.0a1.5 1.5 0 0 1 -1.5 1.5h-3.0a1.5 1.5 0 0 1 -1.5 -1.5v-3.0a1.5 1.5 0 0 1 1.5 -1.5zM5.5 14h3.0a1.5 1.5 0 0 1 1.5 1.5v3.0a1.5 1.5 0 0 1 -1.5 1.5h-3.0a1.5 1.5 0 0 1 -1.5 -1.5v-3.0a1.5 1.5 0 0 1 1.5 -1.5zM15.5 14h3.0a1.5 1.5 0 0 1 1.5 1.5v3.0a1.5 1.5 0 0 1 -1.5 1.5h-3.0a1.5 1.5 0 0 1 -1.5 -1.5v-3.0a1.5 1.5 0 0 1 1.5 -1.5z"
    readonly property string updates: "M12 4v11M7 11l5 5 5-5M5 20h14"
    readonly property string accounts: "M8 8a4 4 0 1 0 8 0a4 4 0 1 0 -8 0zM4 20c1-4 4.5-6 8-6s7 2 8 6"
    readonly property string migration: "M4 8h13l-3-3M20 16H7l3 3"
    readonly property string companion: "M9 3h6a2 2 0 0 1 2 2v14a2 2 0 0 1 -2 2h-6a2 2 0 0 1 -2 -2v-14a2 2 0 0 1 2 -2zM11 18h2"
    readonly property string about: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0zM12 11v6M12 7.5v.5"

    // Lignes de réglage
    readonly property string theme: "M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0zM12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4"
    readonly property string accent: "M12 3l7 9a7 7 0 1 1-14 0z"
    readonly property string taskbar: "M5 4h14a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2zM8 16h8"
    readonly property string floating: "M6 13h12a3 3 0 0 1 3 3v0a3 3 0 0 1 -3 3h-12a3 3 0 0 1 -3 -3v0a3 3 0 0 1 3 -3zM6 8h12"
    readonly property string corners: "M4 20V10a6 6 0 0 1 6-6h10"
    readonly property string textSize: "M5 19L10 5h4l5 14M8 13h8"
    readonly property string wallpaper: "M5 4h14a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2zM3 17l5-5 4 4 3-3 6 6M14.0 9a1.5 1.5 0 1 0 3.0 0a1.5 1.5 0 1 0 -3.0 0z"
    readonly property string clock: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0zM12 7v5l3 2"
    readonly property string scale: "M4 9V4h5M20 15v5h-5M4 4l6 6M20 20l-6-6"
    readonly property string resolution: "M5 5h14a2 2 0 0 1 2 2v10a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-10a2 2 0 0 1 2 -2zM7 12h10M9 10l-2 2 2 2M15 10l2 2-2 2"
    readonly property string keyboard: "M5 6h14a2 2 0 0 1 2 2v8a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-8a2 2 0 0 1 2 -2zM7 10h.5M11 10h.5M15 10h.5M8 14h8"
    readonly property string repeat: "M17 3l3 3-3 3M4 11V9a3 3 0 0 1 3-3h13M7 21l-3-3 3-3M20 13v2a3 3 0 0 1-3 3H4"

    // Appareils Bluetooth
    readonly property string headset: "M4 15v-3a8 8 0 0 1 16 0v3M4 14h3v5H4zM17 14h3v5h-3z"
    readonly property string mouse: "M12 3a5 5 0 0 1 5 5v8a5 5 0 0 1-10 0V8a5 5 0 0 1 5-5zM12 7v3"
    readonly property string speaker: "M7 3h10v18H7zM9.5 14a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0M12 7h.1"
    readonly property string gamepad: "M7 8h10a4 4 0 0 1 4 4v3a2 2 0 0 1-3.5 1.3L16 15H8l-1.5 1.3A2 2 0 0 1 3 15v-3a4 4 0 0 1 4-4zM8 10.5v3M6.5 12h3M16 12h.1"
    readonly property string television: "M3 6h18v11H3zM8 21h8"
    readonly property string battery: "M3 8h16v8H3zM21.5 11v2"

    // Réseau (le signal Wi-Fi à quatre barres est « network »)
    readonly property string wifi1: "M12 17.5h.1"
    readonly property string wifi2: "M10 16.5a3 3 0 0 1 4 0M12 19h.1"
    readonly property string wifi3: "M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0"
    readonly property string ethernet: "M4 5h16v11h-4v3H8v-3H4zM8 5v4M12 5v4M16 5v4"
    readonly property string globe: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0zM3 12h18M12 3c3 3 3 15 0 18c-3-3-3-15 0-18"
    readonly property string shield: "M12 3l8 3v6c0 4.5-3.5 7.5-8 9-4.5-1.5-8-4.5-8-9V6z"

    // Interface
    readonly property string add: "M12 5v14M5 12h14"
    readonly property string more: "M6 12h.1M12 12h.1M18 12h.1"
    readonly property string check: "M5 12.5l4.5 4.5L19 7.5"
    readonly property string chevronDown: "M6 9l6 6 6-6"
    readonly property string chevronUp: "M6 15l6-6 6 6"
    readonly property string spinner: "M12 3a9 9 0 1 0 9 9"
    readonly property string search: "M4.5 11a6.5 6.5 0 1 0 13.0 0a6.5 6.5 0 1 0 -13.0 0zM16 16l4.5 4.5"
    readonly property string minimize: "M6 12h12"
    readonly property string maximize: "M8 6h8a2 2 0 0 1 2 2v8a2 2 0 0 1 -2 2h-8a2 2 0 0 1 -2 -2v-8a2 2 0 0 1 2 -2z"
    readonly property string close: "M6 6l12 12M18 6L6 18"
}
