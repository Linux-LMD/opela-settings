import QtQuick

// Une entrée de la navigation (cf. SettingsCatalog).
QtObject {
    required property string key
    required property string title
    property string icon
    property string iconFill
    property string keywords        // mots supplémentaires pour la recherche
    property int badge: 0           // pastille affichée si > 0
    property Component page         // absent : page « bientôt disponible »

    // Recherche sans tenir compte de la casse ni des accents.
    function matches(query: string): bool {
        const fold = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
        return fold(title + " " + keywords).includes(fold(query.trim()))
    }
}
