import QtQuick
import Opela.Settings

// Texte aux réglages typographiques par défaut.
Text {
    color: SettingsTheme.ink
    font.family: SettingsTheme.fontFamily
    font.pixelSize: SettingsTheme.fontBody
    elide: Text.ElideRight
    // Certains textes viennent de l'extérieur (noms d'appareils) : jamais interprétés comme du HTML.
    textFormat: Text.PlainText
}
