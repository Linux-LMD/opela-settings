//! Section Bluetooth de « Bluetooth et appareils » : pont entre l'interface (globale Slint
//! `BluetoothUi`) et le client BlueZ de `opela::bluetooth`. Le client publie des instantanés sur
//! son fil de travail ; `slint::invoke_from_event_loop` les ramène sur le fil de l'interface, où
//! chaque liste d'appareils est mise à jour en place (`KeyedList` rejouée sur un `VecModel` :
//! lignes, focus et détails ouverts survivent aux actualisations).
//!
//! Le client ne vit que pendant que la page est affichée (`activate` / `deactivate`) : tant qu'il
//! existe, la machine recherche des appareils, est visible et répond aux demandes d'appairage.

use std::cell::RefCell;
use std::rc::Rc;

use opela::bluetooth::{BluetoothClient, Change, DeviceEntry, KeyedList, Operation, State};
use slint::{ComponentHandle, Model, ModelRc, VecModel};

use crate::{BluetoothUi, BtDevice, MainWindow};

/// Listes affichées, côté fil de l'interface.
#[derive(Default)]
struct Lists {
    connected: KeyedList<DeviceEntry>,
    paired: KeyedList<DeviceEntry>,
    nearby: KeyedList<DeviceEntry>,
}

thread_local! {
    static LISTS: RefCell<Lists> = RefCell::new(Lists::default());
}

type Shared = Rc<RefCell<Option<BluetoothClient>>>;

/// Relie l'interface Bluetooth à la fenêtre. Le client BlueZ démarre à l'affichage de la page.
pub fn attach(window: &MainWindow) {
    let client: Shared = Rc::new(RefCell::new(None));
    let ui = window.global::<BluetoothUi>();

    let weak = window.as_weak();
    let shared = Rc::clone(&client);
    ui.on_activate(move || {
        if shared.borrow().is_some() {
            return;
        }
        let new = BluetoothClient::start();
        let updates = new.subscribe();
        *shared.borrow_mut() = Some(new);
        let weak = weak.clone();
        std::thread::spawn(move || {
            for state in updates {
                let weak = weak.clone();
                // Fenêtre fermée entre-temps : rien à mettre à jour.
                if slint::invoke_from_event_loop(move || {
                    if let Some(window) = weak.upgrade() {
                        apply(&window, &state);
                    }
                })
                .is_err()
                {
                    break;
                }
            }
        });
    });

    let shared = Rc::clone(&client);
    ui.on_deactivate(move || {
        // La dernière copie du client arrête la recherche et libère l'agent (appels D-Bus) :
        // hors du fil de l'interface.
        if let Some(old) = shared.borrow_mut().take() {
            std::thread::spawn(move || drop(old));
        }
    });

    macro_rules! command {
        ($on:ident, |$client:ident $(, $arg:ident)*| $body:expr) => {{
            let shared = Rc::clone(&client);
            ui.$on(move |$($arg),*| {
                if let Some($client) = shared.borrow().as_ref() {
                    $body
                }
            });
        }};
    }
    command!(on_set_powered, |c, on| c.set_powered(on));
    command!(on_set_show_unnamed, |c, on| c.set_show_unnamed(on));
    command!(on_search, |c| c.search());
    command!(on_pair, |c, device| c.pair(&device));
    command!(on_cancel_pairing, |c, device| c.cancel_pairing(&device));
    command!(on_connect, |c, device| c.connect(&device));
    command!(on_disconnect, |c, device| c.disconnect(&device));
    command!(on_set_trusted, |c, device, on| c.set_trusted(&device, on));
    command!(on_remove, |c, device| c.remove(&device));
    command!(on_refuse, |c| c.refuse());
    command!(on_clear_error, |c| c.clear_error());

    let shared = Rc::clone(&client);
    ui.on_accept(move |code| shared.borrow().as_ref().is_some_and(|c| c.accept(code.trim())));
}

fn row(entry: &DeviceEntry) -> BtDevice {
    BtDevice {
        path: entry.path.as_str().into(),
        name: entry.name.as_str().into(),
        address: entry.address.as_str().into(),
        kind: entry.kind.as_str().into(),
        operation: entry.operation.map_or("", Operation::as_str).into(),
        battery: entry.battery.map_or(-1, i32::from),
        strength: i32::from(entry.strength),
        trusted: entry.trusted,
    }
}

/// Met à jour le modèle d'une liste : rejoue les différences de la `KeyedList` sur le `VecModel`.
/// Un modèle qui n'est pas encore un `VecModel` (premier affichage, nouvelle fenêtre) est créé.
fn sync(
    model: &ModelRc<BtDevice>,
    list: &mut KeyedList<DeviceEntry>,
    wanted: &[DeviceEntry],
) -> Option<ModelRc<BtDevice>> {
    let Some(vec) = model.as_any().downcast_ref::<VecModel<BtDevice>>() else {
        *list = KeyedList::new();
        list.update(wanted);
        return Some(ModelRc::new(VecModel::from(
            wanted.iter().map(row).collect::<Vec<_>>(),
        )));
    };
    for change in list.update(wanted) {
        match change {
            Change::Removed { row } => {
                vec.remove(row);
            }
            Change::Inserted { row: at, item } => vec.insert(at, row(&item)),
            Change::Moved { from, to } => {
                if let Some(moved) = vec.row_data(from) {
                    vec.remove(from);
                    vec.insert(to, moved);
                }
            }
            Change::Changed { row: at, item } => vec.set_row_data(at, row(&item)),
        }
    }
    None
}

/// Reporte un instantané sur la globale `BluetoothUi`.
pub fn apply(window: &MainWindow, state: &State) {
    let ui = window.global::<BluetoothUi>();
    ui.set_service_running(state.service_running);
    ui.set_available(state.available);
    ui.set_powered(state.powered);
    ui.set_discoverable(state.discoverable);
    ui.set_scanning(state.scanning);
    ui.set_show_unnamed(state.show_unnamed);
    ui.set_adapter_name(state.adapter_name.as_str().into());
    ui.set_unnamed_count(i32::try_from(state.unnamed_count).unwrap_or(i32::MAX));
    ui.set_error(state.error.clone().unwrap_or_default().into());

    LISTS.with_borrow_mut(|lists| {
        if let Some(model) = sync(&ui.get_connected(), &mut lists.connected, &state.connected) {
            ui.set_connected(model);
        }
        if let Some(model) = sync(&ui.get_paired(), &mut lists.paired, &state.paired) {
            ui.set_paired(model);
        }
        if let Some(model) = sync(&ui.get_nearby(), &mut lists.nearby, &state.nearby) {
            ui.set_nearby(model);
        }
    });

    // Le sujet change avec chaque nouvelle demande (la boîte repart d'un champ vide), pas quand un
    // code affiché est seulement répété.
    match &state.request {
        Some(request) => {
            ui.set_request_subject(format!("{} {}", request.kind.as_str(), request.device_path).into());
            ui.set_request_device_name(request.device_name.as_str().into());
            ui.set_request_code(request.code.as_str().into());
            ui.set_request_kind(request.kind.as_str().into());
        }
        None => {
            ui.set_request_kind("".into());
            ui.set_request_subject("".into());
            ui.set_request_code("".into());
        }
    }
}

#[cfg(test)]
pub(crate) mod demo {
    use opela::bluetooth::{Request, RequestKind};

    use super::*;

    fn entry(id: &str, name: &str, kind: &str) -> DeviceEntry {
        DeviceEntry {
            path: format!("/org/bluez/hci0/dev_{id}"),
            name: name.into(),
            address: id.replace('_', ":"),
            kind: kind.into(),
            operation: None,
            battery: None,
            strength: 0,
            trusted: true,
        }
    }

    /// État factice : appareils connectés, appairés et à proximité, un appairage en cours.
    pub fn state() -> State {
        let mut headset = entry("00_11_22_33_44_55", "Casque Studio", "audio-headset");
        headset.battery = Some(78);
        let mut mouse = entry("00_11_22_33_44_66", "Souris faible batterie", "input-mouse");
        mouse.battery = Some(4);
        let keyboard = entry("00_11_22_33_44_77", "Clavier compact", "input-keyboard");
        let mut speaker = entry("00_11_22_33_44_88", "Enceinte hors de portée", "audio-card");
        speaker.operation = Some(Operation::Connect);
        let mut phone = entry("AA_BB_CC_DD_EE_01", "Téléphone de Marie", "phone");
        phone.strength = 3;
        let mut pad = entry("AA_BB_CC_DD_EE_02", "Manette sans fil", "input-gaming");
        pad.strength = 2;
        pad.operation = Some(Operation::Pair);
        let mut tv = entry("AA_BB_CC_DD_EE_03", "Téléviseur salon", "video-display");
        tv.strength = 1;
        State {
            service_running: true,
            available: true,
            powered: true,
            discoverable: true,
            scanning: true,
            adapter_name: "opela-vm".into(),
            unnamed_count: 3,
            connected: vec![headset, mouse],
            paired: vec![keyboard, speaker],
            nearby: vec![phone, pad, tv],
            ..State::default()
        }
    }

    pub fn with_request(kind: RequestKind, code: &str) -> State {
        let mut state = state();
        state.request = Some(Request {
            kind,
            device_path: "/org/bluez/hci0/dev_AA_BB_CC_DD_EE_01".into(),
            device_name: "Téléphone de Marie".into(),
            code: code.into(),
        });
        state
    }
}

#[cfg(test)]
mod tests {
    use opela::bluetooth::RequestKind;

    use super::*;

    #[test]
    fn lists_are_replayed_on_the_models() {
        let window = crate::tests::headless_window();
        let mut state = demo::state();
        apply(&window, &state);
        let ui = window.global::<BluetoothUi>();
        assert_eq!(ui.get_connected().row_count(), 2);
        assert_eq!(ui.get_nearby().row_count(), 3);

        state.connected.reverse();
        state.nearby.remove(0);
        state.paired[0].trusted = false;
        apply(&window, &state);
        let names: Vec<_> = ui.get_connected().iter().map(|d| d.name.to_string()).collect();
        assert_eq!(names, ["Souris faible batterie", "Casque Studio"]);
        assert_eq!(ui.get_nearby().row_count(), 2);
        assert!(!ui.get_paired().row_data(0).unwrap().trusted);
        assert_eq!(ui.get_nearby().row_data(0).unwrap().operation, "Pair");
        assert_eq!(ui.get_connected().row_data(1).unwrap().battery, 78);
    }

    #[test]
    fn request_is_exposed() {
        let window = crate::tests::headless_window();
        apply(&window, &demo::with_request(RequestKind::Confirm, "004217"));
        let ui = window.global::<BluetoothUi>();
        assert_eq!(ui.get_request_kind(), "confirm");
        assert_eq!(ui.get_request_code(), "004217");
        apply(&window, &demo::state());
        assert_eq!(ui.get_request_kind(), "");
    }
}
