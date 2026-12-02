//! Réglages écrits par Paramètres dans `desktop.ini` : une [`Change`] par action de l'utilisateur,
//! convertie en paire `section/clé` + valeur au format que lit `opela::settings` (et le
//! compositeur). Les valeurs inconnues sont refusées : un fichier édité n'est jamais corrompu.

use opela::settings::MAX_CORNER_RADIUS;

/// Un réglage modifié depuis l'interface.
#[derive(Debug, Clone, PartialEq)]
pub enum Change {
    Theme(String),
    Accent(String),
    PanelEdge(String),
    TaskbarAlignment(String),
    FloatingPanel(bool),
    CornerRadius(i32),
    TextSize(String),
    Wallpaper(String),
    ClockSeconds(bool),
    KeyboardLayout(String),
    RepeatDelay(i32),
    RepeatRate(i32),
    DisplayScale(f64),
    DisplayMode(String),
}

pub const ACCENTS: [&str; 6] = ["blue", "green", "orange", "purple", "pink", "graphite"];
pub const WALLPAPERS: [&str; 4] = ["nuit", "ocean", "foret", "aurore"];
const THEMES: [&str; 3] = ["light", "dark", "auto"];
const EDGES: [&str; 4] = ["bottom", "top", "left", "right"];
const ALIGNMENTS: [&str; 2] = ["left", "center"];
const TEXT_SIZES: [&str; 4] = ["small", "normal", "large", "xlarge"];

fn text(value: &str, allowed: &[&str]) -> Option<String> {
    allowed.contains(&value).then(|| value.to_owned())
}

impl Change {
    /// Clé du réglage et valeur à écrire ; `None` si la valeur est invalide.
    #[must_use]
    pub fn entry(&self) -> Option<(&'static str, String)> {
        let boolean = |b: bool| if b { "true" } else { "false" }.to_owned();
        Some(match self {
            Self::Theme(v) => ("appearance/theme", text(v, &THEMES)?),
            Self::Accent(v) => ("appearance/accent", text(v, &ACCENTS)?),
            Self::PanelEdge(v) => ("panel/edge", text(v, &EDGES)?),
            Self::TaskbarAlignment(v) => ("panel/alignment", text(v, &ALIGNMENTS)?),
            Self::FloatingPanel(b) => ("panel/floating", boolean(*b)),
            Self::CornerRadius(px) => (
                "appearance/cornerRadius",
                (*px).clamp(0, MAX_CORNER_RADIUS).to_string(),
            ),
            Self::TextSize(v) => ("appearance/textSize", text(v, &TEXT_SIZES)?),
            Self::Wallpaper(v) => ("desktop/wallpaper", text(v, &WALLPAPERS)?),
            Self::ClockSeconds(b) => ("panel/clockSeconds", boolean(*b)),
            Self::KeyboardLayout(v) if layout_is_valid(v) => ("keyboard/layout", v.clone()),
            Self::RepeatDelay(ms) if *ms > 0 => ("keyboard/repeatDelay", ms.to_string()),
            Self::RepeatRate(rate) if *rate >= 0 => ("keyboard/repeatRate", rate.to_string()),
            Self::DisplayScale(s) if s.is_finite() && *s > 0.0 => ("display/scale", format_scale(*s)),
            Self::DisplayMode(v) if v.is_empty() || opela::display::Mode::parse(v).is_some() => {
                ("display/mode", v.clone())
            }
            _ => return None,
        })
    }
}

/// Disposition XKB : lettres minuscules (et `_`, `-`) ou vide pour « Système ».
fn layout_is_valid(layout: &str) -> bool {
    layout
        .chars()
        .all(|c| c.is_ascii_lowercase() || c == '_' || c == '-')
}

/// Échelle écrite sans zéros inutiles : `1`, `1.25`, `1.5`, `2`.
#[must_use]
pub fn format_scale(scale: f64) -> String {
    format!("{}", (scale * 100.0).round() / 100.0)
}

/// `value` s'il fait partie de `allowed`, sinon le premier choix (comme le shell).
#[must_use]
pub fn normalized<'a>(value: &'a str, allowed: &'a [&'a str]) -> &'a str {
    allowed
        .iter()
        .find(|a| **a == value)
        .or(allowed.first())
        .copied()
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn entry(change: Change) -> Option<(&'static str, String)> {
        change.entry()
    }

    #[test]
    fn writes_the_keys_the_desktop_reads() {
        assert_eq!(
            entry(Change::Theme("dark".into())),
            Some(("appearance/theme", "dark".into()))
        );
        assert_eq!(
            entry(Change::TaskbarAlignment("left".into())),
            Some(("panel/alignment", "left".into()))
        );
        assert_eq!(
            entry(Change::FloatingPanel(false)),
            Some(("panel/floating", "false".into()))
        );
        assert_eq!(
            entry(Change::ClockSeconds(true)),
            Some(("panel/clockSeconds", "true".into()))
        );
        assert_eq!(
            entry(Change::DisplayScale(1.25)),
            Some(("display/scale", "1.25".into()))
        );
        assert_eq!(
            entry(Change::DisplayScale(1.0)),
            Some(("display/scale", "1".into()))
        );
    }

    #[test]
    fn rejects_unknown_values() {
        assert_eq!(entry(Change::Theme("neon".into())), None);
        assert_eq!(entry(Change::PanelEdge("diagonal".into())), None);
        assert_eq!(entry(Change::KeyboardLayout("fr; rm".into())), None);
        assert_eq!(entry(Change::DisplayMode("grand".into())), None);
        assert_eq!(entry(Change::DisplayScale(0.0)), None);
        assert_eq!(entry(Change::RepeatDelay(0)), None);
    }

    #[test]
    fn corner_radius_is_clamped_and_empty_choices_are_allowed() {
        assert_eq!(
            entry(Change::CornerRadius(99)),
            Some(("appearance/cornerRadius", "20".into()))
        );
        assert_eq!(
            entry(Change::KeyboardLayout(String::new())),
            Some(("keyboard/layout", String::new()))
        );
        assert_eq!(
            entry(Change::DisplayMode(String::new())),
            Some(("display/mode", String::new()))
        );
        assert!(entry(Change::DisplayMode("1920x1080@60000".into())).is_some());
    }

    #[test]
    fn written_values_are_read_back_by_the_desktop() {
        use opela::settings::{set_ini_value, DesktopSettings, PanelEdge, ThemeMode};
        let mut text = String::new();
        for change in [
            Change::Theme("auto".into()),
            Change::PanelEdge("right".into()),
            Change::FloatingPanel(false),
            Change::CornerRadius(7),
            Change::KeyboardLayout("fr".into()),
            Change::RepeatDelay(400),
            Change::RepeatRate(40),
            Change::DisplayScale(1.5),
            Change::DisplayMode("1280x720@60000".into()),
        ] {
            let (key, value) = change.entry().expect("valeur valide");
            let (section, name) = key.split_once('/').expect("section/clé");
            text = set_ini_value(&text, section, name, &value);
        }
        let s = DesktopSettings::parse(&text);
        assert_eq!((s.theme, s.panel_edge), (ThemeMode::Auto, PanelEdge::Right));
        assert!(!s.floating_panel);
        assert_eq!(s.corner_radius, 7);
        assert_eq!(
            (s.keyboard_layout.as_str(), s.repeat_delay, s.repeat_rate),
            ("fr", 400, 40)
        );
        assert_eq!(
            (s.display_scale, s.display_mode.as_str()),
            (1.5, "1280x720@60000")
        );
    }

    #[test]
    fn unknown_choice_shows_the_first_one() {
        assert_eq!(normalized("ocean", &WALLPAPERS), "ocean");
        assert_eq!(normalized("", &WALLPAPERS), "nuit");
        assert_eq!(normalized("rouge", &ACCENTS), "blue");
    }
}
