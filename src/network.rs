//! Section « Réseau et Internet » : pont entre l'interface (globale Slint `NetworkUi`) et le client
//! NetworkManager de `opela::network`. Le client publie des instantanés sur son fil de travail ;
//! `slint::invoke_from_event_loop` les ramène sur le fil de l'interface, qui met à jour des modèles
//! en place (la saisie en cours n'est pas perdue). Les rappels de l'interface appellent les
//! commandes du client.

use std::rc::Rc;

use opela::network::{
    EapMethod, EthernetItem, EthernetState, IpFamilyForm, IpForm, LinkState, NetworkClient, NetworkState,
    PromptInput, PromptKind, SavedItem, Security, VpnItem, WifiItem,
};
use slint::{ComponentHandle, Model, ModelRc, SharedString, VecModel};

use crate::{
    EthernetRow, IpFormData, MainWindow, NetworkUi, PromptAnswer, SavedRow, Segment, VpnRow, WifiRow,
};

/// Relie l'interface réseau à la fenêtre : démarre le client NetworkManager (recherche régulière
/// des réseaux tant que la fenêtre existe).
pub fn attach(window: &MainWindow) {
    let weak = window.as_weak();
    let client = Rc::new(NetworkClient::start(move |snapshot| {
        let weak = weak.clone();
        // Fenêtre fermée entre-temps : rien à mettre à jour.
        let _ = slint::invoke_from_event_loop(move || {
            if let Some(window) = weak.upgrade() {
                apply(&window, &snapshot);
            }
        });
    }));
    bind(window, &client);
}

fn bind(window: &MainWindow, client: &Rc<NetworkClient>) {
    let ui = window.global::<NetworkUi>();
    macro_rules! command {
        ($on:ident, |$client:ident $(, $arg:ident)*| $body:expr) => {{
            let $client = Rc::clone(client);
            ui.$on(move |$($arg),*| $body);
        }};
    }
    command!(on_set_networking_enabled, |c, on| c.set_networking_enabled(on));
    command!(on_set_wifi_enabled, |c, on| c.set_wifi_enabled(on));
    command!(on_set_wifi_adapter, |c, device| c.set_wifi_adapter(&device));
    command!(on_scan, |c| c.scan());
    command!(on_ask_hidden, |c| c.ask_hidden_network());
    command!(on_connect_wifi, |c, key| c.connect_wifi(&key));
    command!(on_connect_ethernet, |c, device, profile| c
        .connect_ethernet(&device, &profile));
    command!(on_disconnect_device, |c, device| c.disconnect_device(&device));
    command!(on_forget, |c, profile| c.forget(&profile));
    command!(on_set_autoconnect, |c, profile, on| c
        .set_autoconnect(&profile, on));
    command!(on_set_metered, |c, profile, on| c.set_metered(&profile, on));
    command!(on_set_vpn_active, |c, profile, on| c.set_vpn_active(&profile, on));
    command!(on_clear_error, |c| c.clear_error());
    command!(on_cancel_prompt, |c| c.cancel_prompt());

    let c = Rc::clone(client);
    ui.on_submit_prompt(move |answer| {
        let state = c.state();
        let Some(prompt) = &state.prompt else {
            return SharedString::new();
        };
        let input = prompt_input(&answer);
        match prompt.check(&input) {
            Ok(()) => {
                c.submit(input);
                SharedString::new()
            }
            Err(problem) => problem.into(),
        }
    });

    let c = Rc::clone(client);
    ui.on_ip_form(move |profile| form_data(&c.state().ip_form(&profile)));

    let c = Rc::clone(client);
    ui.on_apply_ip(move |profile, device, data| {
        let form = ip_form(&data);
        match c.state().check_ip(&profile, &form) {
            Ok(()) => {
                c.apply_ip(&profile, &device, form);
                SharedString::new()
            }
            Err(problem) => problem.into(),
        }
    });
}

// ---------------------------------------------------------------- Conversions

fn prompt_input(answer: &PromptAnswer) -> PromptInput {
    PromptInput {
        password: answer.password.to_string(),
        identity: answer.identity.to_string(),
        method: if answer.method == "ttls" {
            EapMethod::Ttls
        } else {
            EapMethod::Peap
        },
        domain: answer.domain.to_string(),
        ssid: answer.ssid.to_string(),
        security: match answer.security.as_str() {
            "open" => Security::Open,
            "sae" => Security::Sae,
            _ => Security::Wpa,
        },
    }
}

fn family_form(data: &IpFormData, v4: bool) -> IpFamilyForm {
    let (method, address, prefix, gateway, dns) = if v4 {
        (
            &data.v4_method,
            &data.v4_address,
            &data.v4_prefix,
            &data.v4_gateway,
            &data.v4_dns,
        )
    } else {
        (
            &data.v6_method,
            &data.v6_address,
            &data.v6_prefix,
            &data.v6_gateway,
            &data.v6_dns,
        )
    };
    IpFamilyForm {
        method: method.to_string(),
        address: address.to_string(),
        prefix: prefix.to_string(),
        gateway: gateway.to_string(),
        dns: dns.to_string(),
    }
}

fn ip_form(data: &IpFormData) -> IpForm {
    IpForm {
        ipv4: family_form(data, true),
        ipv6: family_form(data, false),
    }
}

fn form_data(form: &IpForm) -> IpFormData {
    let (a, b) = (&form.ipv4, &form.ipv6);
    IpFormData {
        v4_method: a.method.as_str().into(),
        v4_address: a.address.as_str().into(),
        v4_prefix: a.prefix.as_str().into(),
        v4_gateway: a.gateway.as_str().into(),
        v4_dns: a.dns.as_str().into(),
        v6_method: b.method.as_str().into(),
        v6_address: b.address.as_str().into(),
        v6_prefix: b.prefix.as_str().into(),
        v6_gateway: b.gateway.as_str().into(),
        v6_dns: b.dns.as_str().into(),
    }
}

fn facts(list: &[opela::network::Fact]) -> ModelRc<crate::Fact> {
    let rows: Vec<crate::Fact> = list
        .iter()
        .map(|f| crate::Fact {
            label: f.label.as_str().into(),
            value: f.value.as_str().into(),
        })
        .collect();
    ModelRc::new(VecModel::from(rows))
}

fn link(state: LinkState) -> &'static str {
    match state {
        LinkState::Idle => "",
        LinkState::Connecting => "connecting",
        LinkState::Connected => "connected",
    }
}

fn ethernet_row(item: &EthernetItem) -> EthernetRow {
    let profiles: Vec<Segment> = item
        .profiles
        .iter()
        .map(|c| Segment {
            value: c.value.as_str().into(),
            label: c.label.as_str().into(),
        })
        .collect();
    EthernetRow {
        key: item.key.as_str().into(),
        device: item.device.as_str().into(),
        name: item.name.as_str().into(),
        state: match item.state {
            EthernetState::Disconnected => "disconnected",
            EthernetState::Unmanaged => "unmanaged",
            EthernetState::Unplugged => "unplugged",
            EthernetState::Connecting => "connecting",
            EthernetState::Connected => "connected",
        }
        .into(),
        status: item.status.as_str().into(),
        profile: item.profile.as_str().into(),
        profiles: ModelRc::new(VecModel::from(profiles)),
        autoconnect: item.autoconnect,
        metered: item.metered,
        details: facts(&item.details),
    }
}

fn wifi_row(item: &WifiItem) -> WifiRow {
    WifiRow {
        key: item.key.as_str().into(),
        device: item.device.as_str().into(),
        name: item.name.as_str().into(),
        bars: i32::from(item.bars),
        secured: item.secured,
        status: item.status.as_str().into(),
        state: link(item.state).into(),
        profile: item.profile.as_str().into(),
        autoconnect: item.autoconnect,
        metered: item.metered,
        details: facts(&item.details),
    }
}

fn saved_row(item: &SavedItem) -> SavedRow {
    SavedRow {
        key: item.key.as_str().into(),
        name: item.name.as_str().into(),
        status: item.status.as_str().into(),
    }
}

fn vpn_row(item: &VpnItem) -> VpnRow {
    VpnRow {
        key: item.key.as_str().into(),
        name: item.name.as_str().into(),
        state: link(item.state).into(),
        status: item.status.as_str().into(),
    }
}

/// Met à jour un modèle en place : seules les lignes qui diffèrent changent, de sorte que les
/// éléments ouverts (détails, éditeur IP) survivent aux actualisations. Les modèles de lignes
/// (détails, profils) sont recréés : leur comparaison se fait sur le contenu de la ligne.
fn sync<T: Clone + PartialEq + 'static>(model: &ModelRc<T>, rows: Vec<T>) -> Option<ModelRc<T>> {
    let Some(vec) = model.as_any().downcast_ref::<VecModel<T>>() else {
        return Some(ModelRc::new(VecModel::from(rows)));
    };
    let shared = vec.row_count().min(rows.len());
    let mut rows = rows.into_iter();
    for index in 0..shared {
        let Some(row) = rows.next() else { break };
        if vec.row_data(index).as_ref() != Some(&row) {
            vec.set_row_data(index, row);
        }
    }
    while vec.row_count() > shared {
        vec.remove(vec.row_count() - 1);
    }
    for row in rows {
        vec.push(row);
    }
    None
}

fn connectivity(state: &NetworkState) -> &'static str {
    state.connectivity.as_str()
}

/// Reporte un instantané sur la globale `NetworkUi`.
pub fn apply(window: &MainWindow, state: &NetworkState) {
    let ui = window.global::<NetworkUi>();
    ui.set_service_running(state.service_running);
    ui.set_networking_enabled(state.networking_enabled);
    ui.set_wifi_present(state.wifi_present());
    ui.set_wifi_enabled(state.wifi_enabled);
    ui.set_wifi_blocked(state.wifi_blocked);
    ui.set_scanning(state.scanning);
    ui.set_connectivity(connectivity(state).into());
    ui.set_primary(state.primary.as_str().into());
    ui.set_wifi_adapter(state.wifi_adapter.as_str().into());
    ui.set_error(state.error.clone().unwrap_or_default().into());

    macro_rules! lists {
        ($(($get:ident, $set:ident, $rows:expr)),* $(,)?) => {$(
            if let Some(model) = sync(&ui.$get(), $rows) {
                ui.$set(model);
            }
        )*};
    }
    lists!(
        (
            get_wifi_adapters,
            set_wifi_adapters,
            state
                .wifi_adapters
                .iter()
                .map(|c| Segment {
                    value: c.value.as_str().into(),
                    label: c.label.as_str().into(),
                })
                .collect()
        ),
        (
            get_ethernet,
            set_ethernet,
            state.ethernet.iter().map(ethernet_row).collect()
        ),
        (
            get_networks,
            set_networks,
            state.networks.iter().map(wifi_row).collect()
        ),
        (
            get_saved_networks,
            set_saved_networks,
            state.saved_networks.iter().map(saved_row).collect()
        ),
        (get_vpns, set_vpns, state.vpns.iter().map(vpn_row).collect()),
    );

    match &state.prompt {
        Some(prompt) => {
            // Une nouvelle demande recrée la boîte (champs vides) : la fermer d'abord si le type
            // ou le titre change.
            let kind = match prompt.kind {
                PromptKind::Password => "password",
                PromptKind::Enterprise => "enterprise",
                PromptKind::Hidden => "hidden",
            };
            ui.set_prompt_title(prompt.title.as_str().into());
            ui.set_prompt_security(prompt.security.as_str().into());
            ui.set_prompt_message(prompt.message.as_str().into());
            ui.set_prompt_kind(kind.into());
        }
        None => {
            ui.set_prompt_kind("".into());
            ui.set_prompt_message("".into());
        }
    }
}

#[cfg(test)]
pub(crate) mod demo {
    use opela::network::{Choice, Connectivity, Fact, Prompt};

    use super::*;

    fn fact(label: &str, value: &str) -> Fact {
        Fact {
            label: label.into(),
            value: value.into(),
        }
    }

    fn wifi(name: &str, bars: u8, security: Security, state: LinkState, profile: &str) -> WifiItem {
        WifiItem {
            key: format!("wlan0|{name}"),
            device: "/dev/wlan0".into(),
            name: name.into(),
            bars,
            secured: security.needs_password(),
            security,
            status: format!(
                "{}{} · 5 GHz",
                match state {
                    LinkState::Connected => "Connecté · ",
                    LinkState::Connecting => "Connexion… · ",
                    LinkState::Idle if !profile.is_empty() => "Enregistré · ",
                    LinkState::Idle => "",
                },
                security.label()
            ),
            state,
            profile: profile.into(),
            autoconnect: true,
            metered: false,
            details: vec![fact("Sécurité", security.label()), fact("Signal", "80 %")],
        }
    }

    /// État factice : un port connecté, des réseaux Wi-Fi, un VPN et un réseau enregistré.
    pub fn state() -> NetworkState {
        NetworkState {
            service_running: true,
            networking_enabled: true,
            wifi_enabled: true,
            connectivity: Connectivity::Full,
            primary: "Wi-Fi « Maison »".into(),
            wifi_adapters: vec![Choice {
                value: "/dev/wlan0".into(),
                label: "wlan0".into(),
            }],
            wifi_adapter: "/dev/wlan0".into(),
            ethernet: vec![EthernetItem {
                key: "/dev/eth0".into(),
                device: "/dev/eth0".into(),
                name: "eth0".into(),
                state: EthernetState::Unplugged,
                status: "Câble débranché".into(),
                profile: String::new(),
                profiles: Vec::new(),
                autoconnect: true,
                metered: false,
                details: Vec::new(),
            }],
            networks: vec![
                wifi("Maison", 4, Security::Wpa, LinkState::Connected, "/p/maison"),
                wifi("Voisin", 3, Security::Sae, LinkState::Idle, "/p/voisin"),
                wifi("Café", 2, Security::Open, LinkState::Idle, ""),
                wifi("Bureau", 1, Security::Enterprise, LinkState::Idle, ""),
            ],
            saved_networks: vec![SavedItem {
                key: "/p/loin".into(),
                name: "Chez Léa".into(),
                status: Security::Wpa.label().into(),
            }],
            vpns: vec![VpnItem {
                key: "/p/vpn".into(),
                name: "Travail".into(),
                state: LinkState::Idle,
                status: "WireGuard".into(),
            }],
            ..NetworkState::default()
        }
    }

    /// Même état avec une invite de mot de passe (nouvel essai après un refus).
    pub fn with_prompt() -> NetworkState {
        NetworkState {
            prompt: Some(Prompt {
                kind: PromptKind::Password,
                title: "Voisin".into(),
                security: Security::Sae,
                message: "La connexion a échoué : vérifiez le mot de passe.".into(),
                problem: None,
            }),
            ..state()
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ip_form_round_trips_through_slint_struct() {
        let form = IpForm {
            ipv4: IpFamilyForm {
                method: "manual".into(),
                address: "10.0.0.2".into(),
                prefix: "24".into(),
                gateway: "10.0.0.1".into(),
                dns: "1.1.1.1".into(),
            },
            ipv6: IpFamilyForm {
                method: "auto".into(),
                ..IpFamilyForm::default()
            },
        };
        assert_eq!(ip_form(&form_data(&form)), form);
    }

    #[test]
    fn prompt_answer_maps_security_and_method() {
        let answer = PromptAnswer {
            security: "sae".into(),
            method: "ttls".into(),
            password: "x".into(),
            ..PromptAnswer::default()
        };
        let input = prompt_input(&answer);
        assert_eq!((input.security, input.method), (Security::Sae, EapMethod::Ttls));
        assert_eq!(prompt_input(&PromptAnswer::default()).security, Security::Wpa);
    }

    #[test]
    fn sync_updates_in_place() {
        let model = ModelRc::new(VecModel::from(vec![1, 2, 3]));
        assert!(sync(&model, vec![1, 5]).is_none());
        assert_eq!(model.iter().collect::<Vec<_>>(), [1, 5]);
        assert!(sync(&model, vec![1, 5, 7, 8]).is_none());
        assert_eq!(model.row_count(), 4);
        let foreign: ModelRc<i32> = ModelRc::default();
        assert!(sync(&foreign, vec![1]).is_some());
    }
}
