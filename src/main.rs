//! opela-settings : application Paramètres d'Opela. Elle ÉCRIT `desktop.ini` ; le shell et le
//! compositeur le relisent.

slint::include_modules!();

mod bluetooth;
mod catalog;
mod network;
mod preferences;

use std::{cell::RefCell, rc::Rc, time::Duration};

use opela::{
    display::{self, DisplayInfo},
    settings::{self, DesktopSettings, PanelEdge, ThemeMode},
    theme,
};
use preferences::Change;
use slint::{ComponentHandle, Model, ModelRc, SharedString, VecModel};

/// Relecture de l'écran publié par le compositeur.
const POLL: Duration = Duration::from_millis(500);

fn main() -> Result<(), slint::PlatformError> {
    tracing_subscriber::fmt()
        .with_env_filter(tracing_subscriber::EnvFilter::from_default_env())
        .init();
    // L'identifiant Wayland (lien avec opela-settings.desktop) se règle une fois le backend choisi.
    slint::BackendSelector::new().select()?;
    slint::set_xdg_app_id("opela-settings")?;

    let window = MainWindow::new()?;
    window.set_version(env!("CARGO_PKG_VERSION").into());
    window.on_quit_requested(|| {
        let _ = slint::quit_event_loop();
    });
    bind_window_chrome(&window);
    bind_navigation(&window);

    let display = Rc::new(RefCell::new(display::Watcher::new(display::outputs_file())));
    apply_display(&window, &display.borrow().current());
    bind_preferences(&window);
    network::attach(&window);
    bluetooth::attach(&window);

    let weak = window.as_weak();
    // Thème, accent et réglages suivent desktop.ini ; les minuteries doivent vivre autant que la fenêtre.
    let _settings = opela::follow_settings(move |settings, palette| {
        if let Some(window) = weak.upgrade() {
            apply_settings(&window, settings, palette);
        }
    });
    let weak = window.as_weak();
    let poll = slint::Timer::default();
    poll.start(slint::TimerMode::Repeated, POLL, move || {
        let Some(window) = weak.upgrade() else { return };
        if let Some(info) = display.borrow_mut().poll() {
            apply_display(&window, &info);
        }
    });
    window.run()
}

/// Déplacement : la fenêtre n'a pas de décoration (l'agrandissement se fait en Slint).
fn bind_window_chrome(window: &MainWindow) {
    use slint::winit_030::WinitWindowAccessor;

    let weak = window.as_weak();
    window.on_move_requested(move || {
        if let Some(window) = weak.upgrade() {
            // Le compositeur prend la main pour le déplacement (xdg_toplevel.move).
            let _ = window.window().with_winit_window(|w| w.drag_window());
        }
    });
}

/// Recherche et flèches de la navigation, sur le catalogue défini dans `ui/catalog.slint`.
fn bind_navigation(window: &MainWindow) {
    let weak = window.as_weak();
    window.on_search(move |query| {
        let Some(window) = weak.upgrade() else { return };
        let catalog = window.global::<SettingsCatalog>();
        let found: Vec<Category> = catalog
            .get_categories()
            .iter()
            .filter(|c| catalog::matches(&c.title, &c.keywords, &query))
            .collect();
        catalog.set_matches(ModelRc::new(VecModel::from(found)));
    });
    let weak = window.as_weak();
    window.on_step_category(move |offset| {
        let Some(window) = weak.upgrade() else { return };
        let matches: Vec<Category> = window.global::<SettingsCatalog>().get_matches().iter().collect();
        let keys: Vec<&str> = matches.iter().map(|c| c.key.as_str()).collect();
        let current = window.get_current_key();
        let Some(key) = catalog::neighbour(&keys, &current, offset) else {
            return;
        };
        if let Some(category) = matches.iter().find(|c| c.key == key) {
            window.set_current_key(category.key.clone());
            window.set_current_title(category.title.clone());
        }
    });
}

/// Enregistre un réglage dans desktop.ini puis rafraîchit aussitôt l'interface (sans attendre la
/// relecture périodique).
fn save(window: &MainWindow, change: &Change) {
    let Some((key, value)) = change.entry() else {
        tracing::warn!("réglage refusé : {change:?}");
        return;
    };
    let path = settings::settings_file();
    if let Err(error) = settings::save_value(&path, key, &value) {
        tracing::error!("écriture de {} impossible : {error}", path.display());
        return;
    }
    let settings = DesktopSettings::load(&path);
    let palette = theme::palette(&settings, theme::local_hour());
    apply_settings(window, &settings, palette);
}

fn bind_preferences(window: &MainWindow) {
    let state = window.global::<DesktopState>();
    // Chaque rappel `set-*` de la globale devient une `Change`.
    macro_rules! bind {
        ($on:ident, $make:expr) => {{
            let weak = window.as_weak();
            state.$on(move |value| {
                if let Some(window) = weak.upgrade() {
                    let make = $make;
                    if let Some(change) = make(value) {
                        save(&window, &change);
                    }
                }
            });
        }};
    }
    fn text(value: SharedString) -> String {
        value.to_string()
    }
    bind!(on_set_theme, |v: SharedString| Some(Change::Theme(text(v))));
    bind!(on_set_accent, |v: SharedString| Some(Change::Accent(text(v))));
    bind!(on_set_panel_edge, |v: SharedString| Some(Change::PanelEdge(
        text(v)
    )));
    bind!(on_set_taskbar_alignment, |v: SharedString| Some(
        Change::TaskbarAlignment(text(v))
    ));
    bind!(on_set_floating_panel, |v: bool| Some(Change::FloatingPanel(v)));
    bind!(on_set_corner_radius, |v: i32| Some(Change::CornerRadius(v)));
    bind!(on_set_text_size, |v: SharedString| Some(Change::TextSize(text(
        v
    ))));
    bind!(on_set_wallpaper, |v: SharedString| Some(Change::Wallpaper(text(
        v
    ))));
    bind!(on_set_clock_seconds, |v: bool| Some(Change::ClockSeconds(v)));
    bind!(on_set_keyboard_layout, |v: SharedString| Some(
        Change::KeyboardLayout(text(v))
    ));
    bind!(on_set_repeat_delay, |v: SharedString| v
        .parse()
        .ok()
        .map(Change::RepeatDelay));
    bind!(on_set_repeat_rate, |v: SharedString| v
        .parse()
        .ok()
        .map(Change::RepeatRate));
    bind!(on_set_display_scale, |v: SharedString| v
        .parse()
        .ok()
        .map(Change::DisplayScale));
    bind!(on_set_display_mode, |v: SharedString| Some(Change::DisplayMode(
        text(v)
    )));
}

/// Reporte les réglages et la palette sur la fenêtre (Slint instancie les globales par fenêtre).
fn apply_settings(window: &MainWindow, settings: &DesktopSettings, palette: theme::Palette) {
    opela::apply_theme!(window, Theme, palette);
    window
        .global::<SettingsTheme>()
        .set_corner_radius(settings.corner_radius);

    let state = window.global::<DesktopState>();
    state.set_theme(
        match settings.theme {
            ThemeMode::Light => "light",
            ThemeMode::Dark => "dark",
            ThemeMode::Auto => "auto",
        }
        .into(),
    );
    state.set_accent(preferences::normalized(&settings.accent, &preferences::ACCENTS).into());
    state.set_panel_edge(
        match settings.panel_edge {
            PanelEdge::Bottom => "bottom",
            PanelEdge::Top => "top",
            PanelEdge::Left => "left",
            PanelEdge::Right => "right",
        }
        .into(),
    );
    state.set_taskbar_alignment(if settings.taskbar_left { "left" } else { "center" }.into());
    state.set_floating_panel(settings.floating_panel);
    state.set_corner_radius(settings.corner_radius);
    state.set_text_size(settings.text_size.as_str().into());
    state.set_wallpaper(preferences::normalized(&settings.wallpaper, &preferences::WALLPAPERS).into());
    state.set_clock_seconds(settings.clock_seconds);
    state.set_keyboard_layout(settings.keyboard_layout.as_str().into());
    state.set_repeat_delay(settings.repeat_delay);
    state.set_repeat_rate(settings.repeat_rate);
    state.set_display_scale(preferences::format_scale(settings.display_scale).into());
    state.set_display_mode(settings.display_mode.as_str().into());
}

/// Écran publié par le compositeur : nom, taille et modes proposés.
fn apply_display(window: &MainWindow, info: &DisplayInfo) {
    let state = window.global::<DesktopState>();
    state.set_display_name(info.name.as_str().into());
    state.set_display_size(format!("{} × {}", info.width, info.height).into());
    let modes: Vec<Segment> = std::iter::once(Segment {
        value: SharedString::new(),
        label: "Automatique".into(),
    })
    .chain(info.modes.iter().filter(|_| !info.modes.is_empty()).map(|mode| {
        Segment {
            value: mode.as_str().into(),
            label: display::Mode::parse(mode)
                .map_or_else(|| mode.clone(), display::Mode::label)
                .into(),
        }
    }))
    .collect();
    // Sans mode publié, la page n'affiche pas le choix de résolution.
    let modes = if info.modes.is_empty() { Vec::new() } else { modes };
    state.set_display_modes(ModelRc::new(VecModel::from(modes)));
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use slint::platform::software_renderer::{
        MinimalSoftwareWindow, PremultipliedRgbaColor, RepaintBufferType,
    };
    use slint::platform::{Platform, WindowAdapter};
    use slint::{PhysicalSize, PlatformError};

    use super::*;

    thread_local! {
        static NEXT_WINDOW: RefCell<Option<Rc<MinimalSoftwareWindow>>> = const { RefCell::new(None) };
    }

    struct TestPlatform;

    impl Platform for TestPlatform {
        fn create_window_adapter(&self) -> Result<Rc<dyn WindowAdapter>, PlatformError> {
            NEXT_WINDOW
                .with_borrow_mut(Option::take)
                .map(|w| w as Rc<dyn WindowAdapter>)
                .ok_or_else(|| PlatformError::Other("fenêtre de test manquante".into()))
        }
    }

    /// Fenêtre principale sans écran, pour les tests qui lisent ou renseignent des globales.
    pub(crate) fn headless_window() -> MainWindow {
        let adapter = MinimalSoftwareWindow::new(RepaintBufferType::NewBuffer);
        NEXT_WINDOW.with_borrow_mut(|next| *next = Some(Rc::clone(&adapter)));
        // Déjà fait sur ce fil : l'erreur est sans importance.
        let _ = slint::platform::set_platform(Box::new(TestPlatform));
        MainWindow::new().expect("fenêtre")
    }

    fn write_ppm(name: &str, width: u32, height: u32, pixels: &[PremultipliedRgbaColor]) {
        let dir = std::env::var("OPELA_SNAPSHOT_DIR").expect("OPELA_SNAPSHOT_DIR");
        let mut data = format!("P6\n{width} {height}\n255\n").into_bytes();
        for p in pixels {
            // Prémultiplié sur gris : les coins transparents ressortent.
            let over = |c: u8| (u16::from(c) + 200 * (255 - u16::from(p.alpha)) / 255).min(255) as u8;
            data.extend_from_slice(&[over(p.red), over(p.green), over(p.blue)]);
        }
        std::fs::write(format!("{dir}/{name}.ppm"), data).expect("écriture de l'image");
    }

    /// Rendu hors écran de chaque page, en clair et en sombre :
    /// `OPELA_SNAPSHOT_DIR=… cargo test -p opela-settings snapshot -- --ignored`.
    #[test]
    #[ignore = "écrit des images ; nécessite OPELA_SNAPSHOT_DIR"]
    fn snapshot_pages() {
        slint::platform::set_platform(Box::new(TestPlatform)).expect("plateforme");
        for dark in [false, true] {
            for (name, key) in [
                ("appearance", "appearance"),
                ("display", "display"),
                ("devices", "devices"),
                ("bluetooth", "devices"),
                ("bluetooth-confirm", "devices"),
                ("bluetooth-pin", "devices"),
                ("network", "network"),
                ("network-prompt", "network"),
                ("about", "about"),
                ("sound", "sound"),
            ] {
                let adapter = MinimalSoftwareWindow::new(RepaintBufferType::NewBuffer);
                NEXT_WINDOW.with_borrow_mut(|next| *next = Some(Rc::clone(&adapter)));
                let window = MainWindow::new().expect("fenêtre");
                let settings = DesktopSettings {
                    theme: if dark { ThemeMode::Dark } else { ThemeMode::Light },
                    ..Default::default()
                };
                apply_settings(&window, &settings, theme::palette(&settings, 12));
                apply_display(
                    &window,
                    &DisplayInfo::parse(
                        "[output]\nname=Virtual-1\nwidth=1920\nheight=1080\nmodes=1920x1080@60000,1280x720@60000\n",
                    ),
                );
                let catalog = window.global::<SettingsCatalog>().get_categories();
                let category = catalog.iter().find(|c| c.key == key).expect("catégorie");
                if key == "network" {
                    let demo = if name == "network-prompt" {
                        network::demo::with_prompt()
                    } else {
                        network::demo::state()
                    };
                    network::apply(&window, &demo);
                }
                if key == "devices" && name.starts_with("bluetooth") {
                    use opela::bluetooth::RequestKind;
                    let demo = match name {
                        "bluetooth-confirm" => bluetooth::demo::with_request(RequestKind::Confirm, "004217"),
                        "bluetooth-pin" => bluetooth::demo::with_request(RequestKind::Pin, ""),
                        _ => bluetooth::demo::state(),
                    };
                    bluetooth::apply(&window, &demo);
                }
                window.set_current_key(category.key);
                window.set_current_title(category.title);
                window.show().expect("affichage");
                let (width, height) = (
                    1152_u32,
                    if name.starts_with("bluetooth") {
                        1250_u32
                    } else {
                        1000_u32
                    },
                );
                adapter.set_size(PhysicalSize::new(width, height));
                let mut pixels = vec![PremultipliedRgbaColor::default(); (width * height) as usize];
                assert!(adapter.draw_if_needed(|renderer| {
                    renderer.render(&mut pixels, width as usize);
                }));
                write_ppm(
                    &format!("{name}-{}", if dark { "dark" } else { "light" }),
                    width,
                    height,
                    &pixels,
                );
            }
        }
    }
}
