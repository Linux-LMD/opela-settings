//! Recherche dans le catalogue des catégories (`ui/catalog.slint`) : sans tenir compte de la casse
//! ni des accents, et navigation aux flèches parmi les catégories affichées.

/// Minuscules sans accents (français) : « Réseau » et « reseau » se correspondent.
#[must_use]
pub fn fold(text: &str) -> String {
    text.chars()
        .flat_map(char::to_lowercase)
        .map(|c| match c {
            'à' | 'â' | 'ä' => 'a',
            'ç' => 'c',
            'é' | 'è' | 'ê' | 'ë' => 'e',
            'î' | 'ï' => 'i',
            'ô' | 'ö' => 'o',
            'ù' | 'û' | 'ü' => 'u',
            'ÿ' => 'y',
            other => other,
        })
        .collect()
}

/// Vrai si `query` apparaît dans le titre ou les mots-clés ; une requête vide correspond à tout.
#[must_use]
pub fn matches(title: &str, keywords: &str, query: &str) -> bool {
    fold(&format!("{title} {keywords}")).contains(fold(query.trim()).as_str())
}

/// Clé de la catégorie voisine de `current` (décalage `offset`, borné aux extrémités) parmi
/// `keys`, dans l'ordre affiché. Une clé courante absente (filtrée) part du début.
#[must_use]
pub fn neighbour<'a>(keys: &[&'a str], current: &str, offset: i32) -> Option<&'a str> {
    let last = i32::try_from(keys.len()).ok()? - 1;
    if last < 0 {
        return None;
    }
    let from = keys
        .iter()
        .position(|k| *k == current)
        .and_then(|i| i32::try_from(i).ok())
        .unwrap_or(0);
    let index = usize::try_from((from + offset).clamp(0, last)).ok()?;
    keys.get(index).copied()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn search_ignores_case_and_accents() {
        assert!(matches("Réseau et Internet", "wifi", "reseau"));
        assert!(matches("Affichage", "écran résolution", "ECRAN"));
        assert!(matches("Son", "", "  "));
        assert!(!matches("Son", "audio", "wifi"));
    }

    #[test]
    fn neighbour_stays_within_the_list() {
        let keys = ["a", "b", "c"];
        assert_eq!(neighbour(&keys, "a", -1), Some("a"));
        assert_eq!(neighbour(&keys, "b", 1), Some("c"));
        assert_eq!(neighbour(&keys, "c", 1), Some("c"));
        assert_eq!(neighbour(&keys, "zzz", 1), Some("b"));
        assert_eq!(neighbour(&[], "a", 1), None);
    }
}
