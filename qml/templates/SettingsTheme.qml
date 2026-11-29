pragma Singleton
import QtQuick
import Opela.Config
import Opela.Style

// Jetons de design de l'application Réglages (thème clair de la maquette).
QtObject {
    // Surfaces
    readonly property color window: "#FAFAFB"
    readonly property color windowBorder: "#C9CED6"
    readonly property color navigation: "#F1F2F5"
    readonly property color card: "#FFFFFF"
    readonly property color cardBorder: "#E4E6EB"
    readonly property color divider: "#EEF0F3"
    readonly property color fill: "#EEF0F3"
    readonly property color fillHover: "#E4E6EB"
    readonly property color controlBorder: "#C9CED6"

    // Encres
    readonly property color ink: "#1A1D23"
    readonly property color inkSoft: "#3A404B"
    readonly property color inkMuted: "#5B6270"
    readonly property color off: "#8A919E"
    readonly property color accentInk: "#FFFFFF"
    readonly property color badge: "#D2451E"
    readonly property color success: "#0F7B0F"

    // Accent choisi par l'utilisateur (liste commune avec le shell, variantes pour fond clair)
    readonly property var accents:
        Theme.accents.map(a => ({ key: a.key, label: a.label, color: a.onLight }))
    readonly property color accent:
        (accents.find(a => a.key === DesktopSettings.accent) ?? accents[0]).color

    // Formes
    readonly property int radius: DesktopSettings.cornerRadius   // cartes et fenêtre
    readonly property int controlRadius: Math.min(8, radius)
    readonly property int pageMargin: 32
    readonly property int gap: 16

    // Typographie
    readonly property string fontFamily: "Inter"
    readonly property int fontTitle: 28
    readonly property int fontBody: 14
    readonly property int fontSmall: 13
}
