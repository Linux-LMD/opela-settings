#include "network_controller.hpp"

#include <QDBusArgument>
#include <QDBusPendingCallWatcher>
#include <QRegularExpression>
#include <QUuid>
#include <algorithm>
#include <chrono>

#include "ip_settings.hpp"

using namespace Qt::StringLiterals;
using namespace std::chrono_literals;
namespace nm = opela::network;

namespace opela::settings {

namespace {
constexpr auto RefreshDelay = 300ms;
constexpr auto ScanPeriod = 20s;
constexpr auto ScanTimeout = 10s;

// Valeurs de l'API D-Bus de NetworkManager.
constexpr uint TypeEthernet = 1;
constexpr uint TypeWifi = 2;
constexpr uint TypeVeth = 20;
constexpr uint DeviceUnmanaged = 10;
constexpr uint DeviceDisconnected = 30;
constexpr uint DevicePrepare = 40;
constexpr uint DeviceNeedAuth = 60;
constexpr uint DeviceActivated = 100;
constexpr uint DeviceDeactivating = 110;
constexpr uint DeviceFailed = 120;
constexpr uint ActiveActivated = 2;
constexpr uint ActiveDeactivated = 4;

const QString WifiType = u"802-11-wireless"_s;
const QString EthernetType = u"802-3-ethernet"_s;
const QString WifiSecurity = u"802-11-wireless-security"_s;
const QString NoPath = u"/"_s;

QVariantMap properties(const nm::Objects& objects, const QString& path, const QString& interface) {
  if (path.isEmpty()) return {};
  return objects.value(QDBusObjectPath{path}).value(interface);
}

QString path_of(const QVariantMap& map, const QString& key) {
  const QString path = map.value(key).value<QDBusObjectPath>().path();
  return path == NoPath ? QString{} : path;
}

QVariantMap fact(const QString& label, const QString& value) {
  return {{u"label"_s, label}, {u"value"_s, value}};
}

// Adresses, passerelle et serveurs DNS obtenus par un appareil.
QVariantList ip_facts(const nm::Objects& objects, const QVariantMap& device) {
  QVariantList facts;
  for (const bool v4 : {true, false}) {
    const QVariantMap config =
        properties(objects, path_of(device, v4 ? u"Ip4Config"_s : u"Ip6Config"_s),
                   v4 ? nm::Ip4Interface : nm::Ip6Interface);
    const QString family = v4 ? u"IPv4"_s : u"IPv6"_s;
    QStringList addresses;
    for (const QVariantMap& entry :
         qdbus_cast<nm::DataList>(config.value(u"AddressData"_s))) {
      addresses.append(u"%1/%2"_s.arg(entry.value(u"address"_s).toString(),
                                      entry.value(u"prefix"_s).toString()));
    }
    if (!addresses.isEmpty()) facts.append(fact(u"Adresse "_s + family, addresses.join(u'\n')));
    const QString gateway = config.value(u"Gateway"_s).toString();
    if (!gateway.isEmpty()) facts.append(fact(u"Passerelle "_s + family, gateway));
    QStringList servers;
    if (v4) {
      for (const QVariantMap& entry :
           qdbus_cast<nm::DataList>(config.value(u"NameserverData"_s))) {
        servers.append(entry.value(u"address"_s).toString());
      }
    } else {
      for (const QByteArray& raw : qdbus_cast<QByteArrayList>(config.value(u"Nameservers"_s))) {
        if (raw.size() != 16) continue;
        servers.append(ip::format_ipv6(raw));
      }
    }
    if (!servers.isEmpty()) facts.append(fact(u"DNS "_s + family, servers.join(u'\n')));
  }
  return facts;
}

QString speed_label(uint megabits) {
  if (megabits >= 1000) return u"%1 Gbit/s"_s.arg(megabits / 1000.0);
  return u"%1 Mbit/s"_s.arg(megabits);
}

QString security_of(uint flags, uint wpa, uint rsn) {
  const uint keys = wpa | rsn;
  if (keys & (0x200U | 0x2000U)) return u"enterprise"_s;
  if (keys & 0x100U) return u"wpa"_s;
  if (keys & 0x400U) return u"sae"_s;
  if (keys & (0x800U | 0x1000U)) return u"owe"_s;
  return (flags & 0x1U) ? u"wep"_s : u"open"_s;
}

QString security_label(const QString& security) {
  if (security == u"open"_s) return u"Ouvert"_s;
  if (security == u"owe"_s) return u"Ouvert chiffré (OWE)"_s;
  if (security == u"wep"_s) return u"WEP (peu sûr)"_s;
  if (security == u"sae"_s) return u"WPA3"_s;
  if (security == u"enterprise"_s) return u"Entreprise (802.1X)"_s;
  return u"WPA / WPA2"_s;
}

QString profile_security(const nm::Settings& settings) {
  const QString key = settings.value(WifiSecurity).value(u"key-mgmt"_s).toString();
  if (key.isEmpty()) return u"open"_s;
  if (key == u"none"_s) return u"wep"_s;
  if (key == u"wpa-psk"_s) return u"wpa"_s;
  if (key == u"sae"_s || key == u"owe"_s) return key;
  return u"enterprise"_s;
}

QString reason_label(uint reason) {
  switch (reason) {
    case 4:
      return u"configuration impossible"_s;
    case 5:
    case 6:
      return u"aucune adresse IP obtenue"_s;
    case 7:
      return u"mot de passe manquant ou refusé"_s;
    case 8:
    case 9:
    case 10:
    case 11:
      return u"l'authentification Wi-Fi a échoué"_s;
    case 15:
    case 16:
    case 17:
      return u"le serveur DHCP ne répond pas"_s;
    case 40:
      return u"câble débranché"_s;
    case 53:
      return u"réseau introuvable"_s;
    default:
      return u"erreur %1 de NetworkManager"_s.arg(reason);
  }
}

// Vide si le mot de passe convient au type de sécurité.
QString check_password(const QString& security, const QString& password) {
  static const QRegularExpression hex64{u"^[0-9A-Fa-f]{64}$"_s};
  if (security == u"wpa"_s) {
    const bool valid = (password.size() >= 8 && password.size() <= 63) ||
                       hex64.match(password).hasMatch();
    return valid ? QString{} : u"Le mot de passe doit contenir de 8 à 63 caractères."_s;
  }
  return password.isEmpty() ? u"Saisissez le mot de passe."_s : QString{};
}

nm::Settings security_settings(const QString& security, const QVariantMap& values) {
  const QString password = values.value(u"password"_s).toString();
  if (security == u"wpa"_s || security == u"sae"_s) {
    return {{WifiSecurity,
             {{u"key-mgmt"_s, security == u"sae"_s ? u"sae"_s : u"wpa-psk"_s},
              {u"psk"_s, password}}}};
  }
  if (security == u"wep"_s) {
    static const QRegularExpression hex{u"^([0-9A-Fa-f]{10}|[0-9A-Fa-f]{26})$"_s};
    // 1 : clé (5 ou 13 caractères, ou hexadécimale) ; 2 : phrase secrète.
    const bool key = password.size() == 5 || password.size() == 13 || hex.match(password).hasMatch();
    return {{WifiSecurity,
             {{u"key-mgmt"_s, u"none"_s},
              {u"wep-key0"_s, password},
              {u"wep-key-type"_s, QVariant::fromValue(key ? 1U : 2U)}}}};
  }
  if (security == u"owe"_s) return {{WifiSecurity, {{u"key-mgmt"_s, u"owe"_s}}}};
  if (security == u"enterprise"_s) {
    const bool ttls = values.value(u"method"_s).toString() == u"ttls"_s;
    // Le certificat du serveur est toujours vérifié : sans cela, un faux point d'accès
    // obtiendrait le mot de passe.
    QVariantMap eap{{u"eap"_s, QStringList{ttls ? u"ttls"_s : u"peap"_s}},
                    {u"identity"_s, values.value(u"identity"_s).toString().trimmed()},
                    {u"password"_s, password},
                    {u"phase2-auth"_s, ttls ? u"pap"_s : u"mschapv2"_s},
                    {u"system-ca-certs"_s, true}};
    const QString domain = values.value(u"domain"_s).toString().trimmed();
    if (!domain.isEmpty()) eap.insert(u"domain-suffix-match"_s, domain);
    return {{WifiSecurity, {{u"key-mgmt"_s, u"wpa-eap"_s}}}, {u"802-1x"_s, eap}};
  }
  return {};
}
}  // namespace

QString NetworkController::Profile::value(const QString& section, const QString& key) const {
  return settings.value(section).value(key).toString();
}

NetworkController::NetworkController(QObject* parent) : QObject{parent} {
  refresh_timer_.setSingleShot(true);
  refresh_timer_.setInterval(RefreshDelay);
  connect(&refresh_timer_, &QTimer::timeout, this, &NetworkController::refresh);
  scan_timer_.setInterval(ScanPeriod);
  connect(&scan_timer_, &QTimer::timeout, this, &NetworkController::scan);
  scanning_timer_.setSingleShot(true);
  scanning_timer_.setInterval(ScanTimeout);
  connect(&scanning_timer_, &QTimer::timeout, this, [this] {
    scanning_ = false;
    emit scanningChanged();
  });

  connect(&manager_, &nm::NetworkManager::changed, this, &NetworkController::schedule_refresh);
  connect(&manager_, &nm::NetworkManager::profileChanged, this,
          [this](const QDBusObjectPath& profile) {
            profiles_.remove(profile.path());  // sera relu
            schedule_refresh();
          });
  connect(&manager_, &nm::NetworkManager::deviceStateChanged, this,
          &NetworkController::on_device_state);
  connect(&manager_, &nm::NetworkManager::activeStateChanged, this,
          &NetworkController::on_active_state);

  refresh();
  scan_timer_.start();
  scan();
}

void NetworkController::setWifiAdapter(const QString& device) {
  if (device == wifi_adapter_) return;
  wifi_adapter_ = device;
  refresh();
}

void NetworkController::setNetworkingEnabled(bool enabled) {
  clearError();
  run(manager_.setNetworkingEnabled(enabled), u"Impossible de modifier l'état du réseau"_s);
}

void NetworkController::setWifiEnabled(bool enabled) {
  clearError();
  const auto result = manager_.setWirelessEnabled(enabled);
  if (!result) {
    report(u"Impossible de modifier l'état du Wi-Fi : %1"_s.arg(result.error().message()));
  }
  refresh();
  if (result && enabled) scan();
}

void NetworkController::scan() {
  if (!wifi_enabled_ || wifi_adapters_.isEmpty()) return;
  for (const QVariant& adapter : std::as_const(wifi_adapters_)) {
    // Un refus (recherche trop rapprochée) est sans conséquence : la liste reste à jour.
    const QString device = adapter.toMap().value(u"value"_s).toString();
    static_cast<void>(manager_.requestScan(QDBusObjectPath{device}));
  }
  scanning_ = true;
  scanning_timer_.start();
  emit scanningChanged();
}

void NetworkController::connectWifi(const QString& key) {
  if (!visible_.contains(key)) return;
  clearError();
  const Network network = visible_.value(key);
  if (!network.profile.isEmpty()) {
    abandon_pending(network.device);
    pending_.insert(network.device, {.network = network, .created = {}});
    run(manager_.activate(QDBusObjectPath{network.profile}, QDBusObjectPath{network.device},
                          QDBusObjectPath{network.access_point}),
        u"Impossible de se connecter à « %1 »"_s.arg(network.name), {},
        [this, device = network.device] { pending_.remove(device); });
  } else if (network.security == u"open"_s || network.security == u"owe"_s) {
    connect_network(network, security_settings(network.security, {}));
  } else {
    ask(network.security == u"enterprise"_s ? u"enterprise"_s : u"password"_s, network);
  }
}

void NetworkController::connectEthernet(const QString& device, const QString& profile) {
  clearError();
  abandon_pending(device);
  const QString name = interfaces_.value(device);
  Pending pending{.network = {.device = device, .name = name}, .created = {}};
  const QString failure = u"Impossible de connecter %1"_s.arg(name);
  const auto failed = [this, device] { pending_.remove(device); };

  // Sans profil précis : celui que le port propose déjà.
  QString chosen = profile;
  if (chosen.isEmpty()) {
    for (const Profile& candidate : std::as_const(profiles_)) {
      const QString bound = candidate.value(u"connection"_s, u"interface-name"_s);
      if (candidate.value(u"connection"_s, u"type"_s) == EthernetType &&
          (bound == name || (bound.isEmpty() && chosen.isEmpty()))) {
        chosen = candidate.path;
        if (bound == name) break;
      }
    }
  }
  if (chosen.isEmpty()) {
    nm::Settings settings = new_profile(u"Ethernet %1"_s.arg(name), EthernetType);
    settings[u"connection"_s].insert(u"interface-name"_s, name);
    pending.created = settings.value(u"connection"_s).value(u"uuid"_s).toString();
    pending_.insert(device, pending);
    run(manager_.addAndActivate(settings, QDBusObjectPath{device}, QDBusObjectPath{NoPath}),
        failure, {}, failed);
  } else {
    pending_.insert(device, pending);
    run(manager_.activate(QDBusObjectPath{chosen}, QDBusObjectPath{device}), failure, {}, failed);
  }
}

void NetworkController::disconnectDevice(const QString& device) {
  clearError();
  abandon_pending(device);
  run(manager_.disconnectDevice(QDBusObjectPath{device}),
      u"Impossible de déconnecter %1"_s.arg(interfaces_.value(device)));
}

void NetworkController::forget(const QString& profile) {
  clearError();
  run(manager_.remove(QDBusObjectPath{profile}), u"Impossible de supprimer le profil"_s);
}

void NetworkController::setAutoconnect(const QString& profile, bool enabled) {
  if (!profiles_.contains(profile)) return;
  clearError();
  nm::Settings settings = profiles_.value(profile).settings;
  settings[u"connection"_s].insert(u"autoconnect"_s, enabled);
  update_profile(profile, settings, u"Impossible de modifier la connexion automatique"_s);
}

void NetworkController::setMetered(const QString& profile, bool metered) {
  if (!profiles_.contains(profile)) return;
  clearError();
  nm::Settings settings = profiles_.value(profile).settings;
  // NMMetered : 1 oui, 2 non.
  settings[u"connection"_s].insert(u"metered"_s, metered ? 1 : 2);
  update_profile(profile, settings, u"Impossible de modifier le réseau limité"_s);
}

void NetworkController::setVpnActive(const QString& profile, bool active) {
  clearError();
  const QString name = profiles_.value(profile).value(u"connection"_s, u"id"_s);
  if (!active) {
    pending_vpns_.remove(active_.value(profile));
    run(manager_.deactivate(QDBusObjectPath{active_.value(profile)}),
        u"Impossible d'arrêter le VPN « %1 »"_s.arg(name));
    return;
  }
  run(manager_.activate(QDBusObjectPath{profile}, QDBusObjectPath{NoPath}),
      u"Impossible de démarrer le VPN « %1 »"_s.arg(name),
      [this, name](const QDBusMessage& reply) {
        pending_vpns_.insert(reply.arguments().value(0).value<QDBusObjectPath>().path(), name);
      });
}

void NetworkController::askHiddenNetwork() {
  if (wifi_adapter_.isEmpty()) return;
  clearError();
  ask(u"hidden"_s, {.device = wifi_adapter_, .hidden = true});
}

QString NetworkController::submit(const QVariantMap& values) {
  const QString kind = prompt_.value(u"kind"_s).toString();
  if (kind.isEmpty()) return {};
  Network network = prompt_network_;
  if (kind == u"hidden"_s) {
    network.name = values.value(u"ssid"_s).toString();
    network.ssid = network.name.toUtf8();
    network.security = values.value(u"security"_s).toString();
    if (network.ssid.isEmpty() || network.ssid.size() > 32) {
      return u"Le nom du réseau doit contenir de 1 à 32 octets."_s;
    }
  }
  if (kind == u"enterprise"_s && values.value(u"identity"_s).toString().trimmed().isEmpty()) {
    return u"Saisissez votre identifiant."_s;
  }
  if (network.security != u"open"_s) {
    const QString problem =
        check_password(network.security, values.value(u"password"_s).toString());
    if (!problem.isEmpty()) return problem;
  }

  const nm::Settings security = security_settings(network.security, values);
  cancelPrompt();
  if (network.profile.isEmpty() || !profiles_.contains(network.profile)) {
    network.profile.clear();
    connect_network(network, security);
    return {};
  }
  // Profil connu dont le mot de passe a été refusé : le corriger, puis réessayer.
  nm::Settings settings = profiles_.value(network.profile).settings;
  for (auto section = security.cbegin(); section != security.cend(); ++section) {
    for (auto entry = section->cbegin(); entry != section->cend(); ++entry) {
      settings[section.key()].insert(entry.key(), entry.value());
    }
  }
  update_profile(network.profile, settings,
                 u"Impossible d'enregistrer le mot de passe de « %1 »"_s.arg(network.name),
                 [this, network] {
                   abandon_pending(network.device);
                   pending_.insert(network.device, {.network = network, .created = {}});
                   run(manager_.activate(QDBusObjectPath{network.profile},
                                         QDBusObjectPath{network.device},
                                         QDBusObjectPath{network.access_point}),
                       u"Impossible de se connecter à « %1 »"_s.arg(network.name), {},
                       [this, device = network.device] { pending_.remove(device); });
                 });
  return {};
}

void NetworkController::cancelPrompt() {
  if (prompt_.isEmpty()) return;
  prompt_.clear();
  emit promptChanged();
}

QVariantMap NetworkController::ipForm(const QString& profile) {
  return ip::read_form(profiles_.value(profile).settings);
}

QString NetworkController::applyIp(const QString& profile, const QString& device,
                                   const QVariantMap& form) {
  clearError();
  const bool existing = profiles_.contains(profile);
  const QString name = interfaces_.value(device);
  nm::Settings settings;
  if (existing) {
    settings = profiles_.value(profile).settings;
  } else {
    settings = new_profile(u"Ethernet %1"_s.arg(name), EthernetType);
    settings[u"connection"_s].insert(u"interface-name"_s, name);
    settings[u"ipv4"_s].insert(u"method"_s, u"auto"_s);
    settings[u"ipv6"_s].insert(u"method"_s, u"auto"_s);
  }
  const QString problem = ip::write_form(settings, form);
  if (!problem.isEmpty()) return problem;

  const QString failure = u"Impossible d'enregistrer la configuration IP"_s;
  // La nouvelle configuration ne s'applique qu'en réactivant la connexion.
  const auto apply = [this, device](const QString& path) {
    if (device.isEmpty() || device_states_.value(device) < DeviceDisconnected) return;
    run(manager_.activate(QDBusObjectPath{path}, QDBusObjectPath{device}),
        u"Configuration enregistrée, mais non appliquée"_s);
  };
  if (!existing) {
    run(manager_.add(settings), failure, [apply](const QDBusMessage& reply) {
      apply(reply.arguments().value(0).value<QDBusObjectPath>().path());
    });
  } else {
    const bool in_use = !device.isEmpty() && device_profile_.value(device) == profile;
    update_profile(profile, settings, failure, [apply, profile, in_use] {
      if (in_use) apply(profile);
    });
  }
  return {};
}

void NetworkController::clearError() {
  if (error_.isEmpty()) return;
  error_.clear();
  emit errorChanged();
}

// ---------------------------------------------------------------- État

void NetworkController::schedule_refresh() {
  // Ne pas relancer un délai en cours : sous un flot de signaux, il n'expirerait jamais.
  if (!refresh_timer_.isActive()) refresh_timer_.start();
}

void NetworkController::read_profiles(const nm::Objects& objects) {
  QHash<QString, Profile> found;
  for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
    if (!object->contains(nm::ProfileInterface)) continue;
    const QString path = object.key().path();
    if (profiles_.contains(path)) {
      found.insert(path, profiles_.value(path));
    } else if (const auto settings = manager_.settings(object.key())) {
      found.insert(path, {.path = path, .settings = *settings});
    }
  }
  profiles_ = found;
}

void NetworkController::refresh() {
  refresh_timer_.stop();

  const auto reply = manager_.objects();
  service_running_ = reply.has_value();
  const nm::Objects objects = reply.value_or(nm::Objects{});
  const QVariantMap root = properties(objects, nm::ManagerPath, nm::ManagerInterface);
  networking_enabled_ = root.value(u"NetworkingEnabled"_s).toBool();
  wifi_enabled_ = root.value(u"WirelessEnabled"_s).toBool();
  wifi_blocked_ = service_running_ && !root.value(u"WirelessHardwareEnabled"_s, true).toBool();
  const uint connectivity = root.value(u"Connectivity"_s).toUInt();
  static const QStringList Connectivity{u"unknown"_s, u"none"_s, u"portal"_s, u"limited"_s,
                                        u"full"_s};
  connectivity_ = Connectivity.value(static_cast<int>(connectivity), u"unknown"_s);
  read_profiles(objects);

  active_.clear();
  for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
    const QVariantMap active = object->value(nm::ActiveInterface);
    if (!active.isEmpty()) {
      active_.insert(path_of(active, u"Connection"_s), object.key().path());
    }
  }

  interfaces_.clear();
  device_states_.clear();
  device_profile_.clear();
  QList<QPair<QString, QString>> wired;     // interface, chemin
  QList<QPair<QString, QString>> wireless;  // interface, chemin
  for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
    const QVariantMap device = object->value(nm::DeviceInterface);
    if (device.isEmpty()) continue;
    const QString path = object.key().path();
    const QString name = device.value(u"Interface"_s).toString();
    const uint type = device.value(u"DeviceType"_s).toUInt();
    const uint state = device.value(u"State"_s).toUInt();
    interfaces_.insert(path, name);
    device_states_.insert(path, state);
    const QVariantMap active =
        properties(objects, path_of(device, u"ActiveConnection"_s), nm::ActiveInterface);
    device_profile_.insert(path, path_of(active, u"Connection"_s));
    // Les paires virtuelles (conteneurs) ne comptent que si NetworkManager les gère.
    if (type == TypeEthernet || (type == TypeVeth && state != DeviceUnmanaged)) {
      wired.append({name, path});
    } else if (type == TypeWifi) {
      wireless.append({name, path});
    }
  }
  std::ranges::sort(wired);
  std::ranges::sort(wireless);

  QList<QVariantMap> ethernet;
  for (const auto& [name, path] : std::as_const(wired)) {
    ethernet.append(ethernet_item(objects, path));
  }

  wifi_adapters_.clear();
  bool adapter_present = false;
  for (const auto& [name, path] : std::as_const(wireless)) {
    wifi_adapters_.append(QVariantMap{{u"value"_s, path}, {u"label"_s, name}});
    adapter_present = adapter_present || path == wifi_adapter_;
    const qlonglong last =
        properties(objects, path, nm::WirelessInterface).value(u"LastScan"_s).toLongLong();
    if (scanning_ && last_scans_.contains(path) && last_scans_.value(path) != last) {
      scanning_ = false;
      scanning_timer_.stop();
      emit scanningChanged();
    }
    last_scans_.insert(path, last);
  }
  if (!adapter_present) wifi_adapter_ = wireless.isEmpty() ? QString{} : wireless.constFirst().second;

  const QVariantMap main =
      properties(objects, path_of(root, u"PrimaryConnection"_s), nm::ActiveInterface);
  primary_.clear();
  if (!main.isEmpty()) {
    const QString type = main.value(u"Type"_s).toString();
    const QString id = main.value(u"Id"_s).toString().simplified();
    primary_ = type == WifiType       ? u"Wi-Fi « %1 »"_s.arg(id)
               : type == EthernetType ? u"Ethernet « %1 »"_s.arg(id)
                                      : u"« %1 »"_s.arg(id);
  }

  ethernet_.update(ethernet);
  networks_.update(network_items(objects));
  saved_.update(saved_items());
  vpns_.update(vpn_items(objects));
  emit stateChanged();
}

// { key, device, name, state, status, profile, profiles: [{ value, label }], autoconnect, metered,
//   details: [{ label, value }] }
QVariantMap NetworkController::ethernet_item(const nm::Objects& objects,
                                             const QString& path) const {
  const QVariantMap device = properties(objects, path, nm::DeviceInterface);
  QVariantMap wired = properties(objects, path, nm::WiredInterface);
  const bool has_carrier = !wired.isEmpty();
  const bool carrier = !has_carrier || wired.value(u"Carrier"_s).toBool();
  const uint speed = wired.value(u"Speed"_s).toUInt();
  const uint state = device.value(u"State"_s).toUInt();
  const QString name = interfaces_.value(path);

  QString kind = u"disconnected"_s;
  QString status = u"Déconnecté"_s;
  if (state == DeviceUnmanaged) {
    kind = u"unmanaged"_s;
    status = u"Non géré par NetworkManager"_s;
  } else if (!carrier) {
    kind = u"unplugged"_s;
    status = u"Câble débranché"_s;
  } else if (state >= DevicePrepare && state < DeviceActivated) {
    kind = u"connecting"_s;
    status = state == DeviceNeedAuth ? u"Authentification…"_s : u"Connexion…"_s;
  } else if (state == DeviceActivated) {
    kind = u"connected"_s;
    status = speed > 0 ? u"Connecté · %1"_s.arg(speed_label(speed)) : u"Connecté"_s;
  } else if (state == DeviceDeactivating) {
    kind = u"connecting"_s;
    status = u"Déconnexion…"_s;
  } else if (state == DeviceFailed) {
    status = u"Échec de la connexion"_s;
  } else if (state < DeviceDisconnected) {
    status = u"Indisponible"_s;
  }

  QVariantList profiles;
  QString current = device_profile_.value(path);
  for (const QDBusObjectPath& available :
       qdbus_cast<QList<QDBusObjectPath>>(device.value(u"AvailableConnections"_s))) {
    if (!profiles_.contains(available.path())) continue;
    profiles.append(QVariantMap{
        {u"value"_s, available.path()},
        {u"label"_s, profiles_.value(available.path()).value(u"connection"_s, u"id"_s)}});
  }
  // Un port débranché ne propose aucun profil : retrouver ceux qui lui sont réservés.
  for (const Profile& profile : profiles_) {
    if (profiles.isEmpty() && profile.value(u"connection"_s, u"type"_s) == EthernetType &&
        profile.value(u"connection"_s, u"interface-name"_s) == name) {
      profiles.append(QVariantMap{{u"value"_s, profile.path},
                                  {u"label"_s, profile.value(u"connection"_s, u"id"_s)}});
    }
  }
  std::ranges::sort(profiles, {}, [](const QVariant& entry) {
    return entry.toMap().value(u"label"_s).toString();
  });
  if (current.isEmpty() && !profiles.isEmpty()) {
    current = profiles.constFirst().toMap().value(u"value"_s).toString();
  }
  const QVariantMap connection = profiles_.value(current).settings.value(u"connection"_s);

  QVariantList details;
  if (state == DeviceActivated) details = ip_facts(objects, device);
  const QString mac = device.value(u"HwAddress"_s, wired.value(u"HwAddress"_s)).toString();
  if (!mac.isEmpty()) details.append(fact(u"Adresse MAC"_s, mac));
  const QString driver = device.value(u"Driver"_s).toString();
  if (!driver.isEmpty()) details.append(fact(u"Pilote"_s, driver));

  return {{u"key"_s, path},
          {u"device"_s, path},
          {u"name"_s, name},
          {u"state"_s, kind},
          {u"status"_s, status},
          {u"profile"_s, current},
          {u"profiles"_s, profiles},
          {u"autoconnect"_s, connection.value(u"autoconnect"_s, true).toBool()},
          {u"metered"_s, connection.value(u"metered"_s).toInt() == 1},
          {u"details"_s, details}};
}

// { key, device, name, bars, security, status, state, profile, autoconnect, metered, details }
QList<QVariantMap> NetworkController::network_items(const nm::Objects& objects) {
  visible_.clear();
  if (wifi_adapter_.isEmpty() || !wifi_enabled_) return {};
  const QVariantMap device = properties(objects, wifi_adapter_, nm::DeviceInterface);
  const QVariantMap wireless = properties(objects, wifi_adapter_, nm::WirelessInterface);
  const QString interface = interfaces_.value(wifi_adapter_);
  const QString active_ap = path_of(wireless, u"ActiveAccessPoint"_s);
  const QString active_profile = device_profile_.value(wifi_adapter_);
  const uint state = device_states_.value(wifi_adapter_);

  struct Seen {
    QString access_point;
    QVariantMap properties;
    uint strength = 0;
    bool active = false;
  };
  // Un réseau regroupe les points d'accès de même nom et de même sécurité.
  QMap<QPair<QByteArray, QString>, Seen> groups;
  for (const QDBusObjectPath& path :
       qdbus_cast<QList<QDBusObjectPath>>(wireless.value(u"AccessPoints"_s))) {
    const QVariantMap ap = properties(objects, path.path(), nm::AccessPointInterface);
    const QByteArray ssid = ap.value(u"Ssid"_s).toByteArray();
    if (ssid.isEmpty()) continue;  // réseau masqué : voir « Réseau masqué »
    const QString security =
        security_of(ap.value(u"Flags"_s).toUInt(), ap.value(u"WpaFlags"_s).toUInt(),
                    ap.value(u"RsnFlags"_s).toUInt());
    Seen& seen = groups[{ssid, security}];
    const uint strength = ap.value(u"Strength"_s).toUInt();
    const bool active = path.path() == active_ap;
    // Le point d'accès utilisé représente son réseau ; sinon le plus fort.
    if (seen.access_point.isEmpty() || active || (!seen.active && strength > seen.strength)) {
      seen = {path.path(), ap, strength, active};
    }
  }

  QList<QVariantMap> items;
  for (auto group = groups.cbegin(); group != groups.cend(); ++group) {
    const auto& [ssid, security] = group.key();
    Network network{.device = wifi_adapter_,
                    .access_point = group->access_point,
                    .name = QString::fromUtf8(ssid).simplified(),
                    .ssid = ssid,
                    .security = security};
    for (const Profile& profile : std::as_const(profiles_)) {
      const QVariantMap wifi = profile.settings.value(WifiType);
      const QString bound = profile.value(u"connection"_s, u"interface-name"_s);
      const QString saved = profile_security(profile.settings);
      if (profile.value(u"connection"_s, u"type"_s) != WifiType ||
          wifi.value(u"ssid"_s).toByteArray() != ssid ||
          wifi.value(u"mode"_s).toString() == u"ap"_s || (!bound.isEmpty() && bound != interface) ||
          // Un point d'accès WPA2/WPA3 accepte aussi un profil WPA3.
          (saved != security && !(security == u"wpa"_s && saved == u"sae"_s &&
                                  (group->properties.value(u"RsnFlags"_s).toUInt() & 0x400U)))) {
        continue;
      }
      // Parmi plusieurs profils d'un même réseau, celui en cours d'utilisation.
      if (network.profile.isEmpty() || profile.path == active_profile) {
        network.profile = profile.path;
      }
    }

    QString status_kind;
    if (group->active && state == DeviceActivated) {
      status_kind = u"connected"_s;
    } else if (state >= DevicePrepare && state < DeviceActivated && !network.profile.isEmpty() &&
               network.profile == active_profile) {
      status_kind = u"connecting"_s;
    }
    const QString key = u"%1|%2|%3"_s.arg(wifi_adapter_, QString::fromLatin1(ssid.toHex()),
                                          security);
    visible_.insert(key, network);

    const uint frequency = group->properties.value(u"Frequency"_s).toUInt();
    const QString band = frequency >= 5925   ? u"6 GHz"_s
                         : frequency >= 3000 ? u"5 GHz"_s
                                             : u"2,4 GHz"_s;
    QVariantList details{
        fact(u"Sécurité"_s, security_label(security)), fact(u"Bande"_s, band),
        fact(u"Signal"_s, u"%1 %"_s.arg(group->strength)),
        fact(u"Point d'accès"_s, group->properties.value(u"HwAddress"_s).toString())};
    if (status_kind == u"connected"_s) {
      const uint bitrate = wireless.value(u"Bitrate"_s).toUInt() / 1000;
      if (bitrate > 0) details.append(fact(u"Débit"_s, speed_label(bitrate)));
      details.append(ip_facts(objects, device));
      details.append(fact(u"Adresse MAC"_s, device.value(u"HwAddress"_s,
                                                        wireless.value(u"HwAddress"_s))
                                               .toString()));
    }

    QStringList status;
    if (status_kind == u"connected"_s) status.append(u"Connecté"_s);
    if (status_kind == u"connecting"_s) {
      status.append(state == DeviceNeedAuth ? u"Authentification…"_s : u"Connexion…"_s);
    }
    if (status_kind.isEmpty() && !network.profile.isEmpty()) status.append(u"Enregistré"_s);
    status << security_label(security) << band;

    const QVariantMap connection = profiles_.value(network.profile).settings.value(u"connection"_s);
    items.append({{u"key"_s, key},
                  {u"device"_s, wifi_adapter_},
                  {u"name"_s, network.name},
                  {u"bars"_s, std::min(4U, 1U + group->strength / 25)},
                  {u"secured"_s, security != u"open"_s && security != u"owe"_s},
                  {u"status"_s, status.join(u" · "_s)},
                  {u"state"_s, status_kind},
                  {u"profile"_s, network.profile},
                  {u"autoconnect"_s, connection.value(u"autoconnect"_s, true).toBool()},
                  {u"metered"_s, connection.value(u"metered"_s).toInt() == 1},
                  {u"details"_s, details}});
  }

  // Connecté, puis enregistrés, puis par signal (en paliers, pour que la liste ne bouge pas sans
  // cesse) et par nom.
  const auto rank = [](const QVariantMap& item) {
    if (!item.value(u"state"_s).toString().isEmpty()) return 0;
    return item.value(u"profile"_s).toString().isEmpty() ? 2 : 1;
  };
  std::ranges::sort(items, [&rank](const QVariantMap& left, const QVariantMap& right) {
    if (rank(left) != rank(right)) return rank(left) < rank(right);
    const uint a = left.value(u"bars"_s).toUInt();
    const uint b = right.value(u"bars"_s).toUInt();
    if (a != b) return a > b;
    const int order = QString::localeAwareCompare(left.value(u"name"_s).toString(),
                                                  right.value(u"name"_s).toString());
    return order != 0 ? order < 0
                      : left.value(u"key"_s).toString() < right.value(u"key"_s).toString();
  });
  return items;
}

// Autres réseaux enregistrés, ni listés ni utilisés par une autre carte : { key, name, status }
QList<QVariantMap> NetworkController::saved_items() const {
  QList<QVariantMap> items;
  for (const Profile& profile : profiles_) {
    if (profile.value(u"connection"_s, u"type"_s) != WifiType) continue;
    const bool listed = std::ranges::any_of(visible_, [&profile](const Network& network) {
      return network.profile == profile.path;
    });
    if (listed || active_.contains(profile.path)) continue;
    items.append({{u"key"_s, profile.path},
                  {u"name"_s, profile.value(u"connection"_s, u"id"_s).simplified()},
                  {u"status"_s, security_label(profile_security(profile.settings))}});
  }
  std::ranges::sort(items, {}, [](const QVariantMap& item) {
    return item.value(u"name"_s).toString().toLower();
  });
  return items;
}

// { key, name, status, state }
QList<QVariantMap> NetworkController::vpn_items(const nm::Objects& objects) const {
  QList<QVariantMap> items;
  for (const Profile& profile : profiles_) {
    const QString type = profile.value(u"connection"_s, u"type"_s);
    if (type != u"vpn"_s && type != u"wireguard"_s) continue;
    const uint state =
        properties(objects, active_.value(profile.path), nm::ActiveInterface)
            .value(u"State"_s)
            .toUInt();
    const QString kind = state == ActiveActivated  ? u"connected"_s
                         : state == 1              ? u"connecting"_s
                                                   : QString{};
    const QString label = type == u"wireguard"_s ? u"WireGuard"_s : u"VPN"_s;
    items.append({{u"key"_s, profile.path},
                  {u"name"_s, profile.value(u"connection"_s, u"id"_s).simplified()},
                  {u"state"_s, kind},
                  {u"status"_s, kind == u"connected"_s    ? label + u" · Connecté"_s
                                : kind == u"connecting"_s ? label + u" · Connexion…"_s
                                                          : label}});
  }
  std::ranges::sort(items, {}, [](const QVariantMap& item) {
    return item.value(u"name"_s).toString().toLower();
  });
  return items;
}

// ---------------------------------------------------------------- Connexions

nm::Settings NetworkController::new_profile(const QString& name, const QString& type) {
  QVariantMap connection{{u"id"_s, name},
                         {u"uuid"_s, QUuid::createUuid().toString(QUuid::WithoutBraces)},
                         {u"type"_s, type}};
  // Sans le droit de créer un profil système, le profil reste propre à l'utilisateur.
  const QString user = qEnvironmentVariable("USER");
  if (!user.isEmpty() &&
      manager_.permission(u"org.freedesktop.NetworkManager.settings.modify.system"_s) !=
          u"yes"_s) {
    connection.insert(u"permissions"_s, QStringList{u"user:%1:"_s.arg(user)});
  }
  return {{u"connection"_s, connection}};
}

void NetworkController::connect_network(const Network& network, const nm::Settings& security) {
  abandon_pending(network.device);
  nm::Settings settings = new_profile(network.name, WifiType);
  QVariantMap wifi{{u"ssid"_s, network.ssid}};
  if (network.hidden) wifi.insert(u"hidden"_s, true);
  settings.insert(WifiType, wifi);
  settings.insert(security);
  const QString uuid = settings.value(u"connection"_s).value(u"uuid"_s).toString();
  pending_.insert(network.device, {.network = network, .created = uuid});
  run(manager_.addAndActivate(settings, QDBusObjectPath{network.device},
                              QDBusObjectPath{network.access_point}),
      u"Impossible de se connecter à « %1 »"_s.arg(network.name), {},
      [this, device = network.device] { pending_.remove(device); });
}

void NetworkController::ask(const QString& kind, const Network& network, const QString& message) {
  prompt_network_ = network;
  prompt_ = {{u"kind"_s, kind},
             {u"title"_s, kind == u"hidden"_s ? u"Réseau masqué"_s : network.name},
             {u"security"_s, network.security},
             {u"message"_s, message}};
  emit promptChanged();
}

// Un essai remplacé ou annulé ne doit pas laisser de profil derrière lui.
void NetworkController::abandon_pending(const QString& device) {
  const Pending pending = pending_.take(device);
  if (!pending.created.isEmpty()) remove_created(pending.created);
}

void NetworkController::remove_created(const QString& uuid) {
  refresh();  // le profil vient peut-être seulement d'apparaître
  for (const Profile& profile : std::as_const(profiles_)) {
    if (profile.value(u"connection"_s, u"uuid"_s) == uuid) {
      run(manager_.remove(QDBusObjectPath{profile.path}),
          u"Impossible de supprimer le profil de l'essai"_s);
      return;
    }
  }
}

void NetworkController::on_device_state(const QDBusObjectPath& device, uint state, uint reason) {
  schedule_refresh();
  const QString path = device.path();
  if (!pending_.contains(path)) return;
  if (state == DeviceActivated) {
    pending_.remove(path);
  } else if (state == DeviceFailed) {
    const Pending pending = pending_.take(path);
    Network network = pending.network;
    // Retenir le profil existant avant de supprimer celui créé pour l'essai.
    if (!pending.created.isEmpty()) {
      network.profile.clear();
      remove_created(pending.created);
    }
    const bool secret = reason == 7 || (reason >= 8 && reason <= 11);
    if (secret && !network.ssid.isEmpty() && network.security != u"open"_s &&
        network.security != u"owe"_s) {
      ask(network.security == u"enterprise"_s ? u"enterprise"_s : u"password"_s, network,
          u"La connexion a échoué : vérifiez le mot de passe."_s);
    } else {
      report(u"Impossible de se connecter à « %1 » : %2."_s.arg(network.name,
                                                               reason_label(reason)));
    }
  }
}

void NetworkController::on_active_state(const QDBusObjectPath& active, uint state, uint reason) {
  schedule_refresh();
  if (!pending_vpns_.contains(active.path())) return;
  if (state == ActiveActivated) {
    pending_vpns_.remove(active.path());
  } else if (state == ActiveDeactivated) {
    const QString name = pending_vpns_.take(active.path());
    // 9 : secrets manquants ; 10 : identification refusée.
    report(u"Le VPN « %1 » n'a pas pu démarrer%2."_s.arg(
        name, reason == 9 || reason == 10
                  ? u" : identifiants manquants ou refusés (à enregistrer avec nmcli)"_s
                  : QString{}));
  }
}

void NetworkController::run(const QDBusPendingCall& call, const QString& failure,
                            std::function<void(const QDBusMessage&)> success,
                            std::function<void()> failed) {
  auto* watcher = new QDBusPendingCallWatcher(call, this);
  connect(watcher, &QDBusPendingCallWatcher::finished, this,
          [this, failure, success = std::move(success),
           failed = std::move(failed)](QDBusPendingCallWatcher* finished) {
            finished->deleteLater();
            if (finished->isError()) {
              const QDBusError error = finished->error();
              const bool denied = error.name().endsWith(u"PermissionDenied"_s) ||
                                  error.name().endsWith(u"NotAuthorized"_s);
              report(u"%1 : %2"_s.arg(failure, denied ? u"autorisation refusée par le système."_s
                                                      : error.message()));
              if (failed) failed();
            } else if (success) {
              success(finished->reply());
            }
            schedule_refresh();
          });
}

void NetworkController::update_profile(const QString& profile, const nm::Settings& settings,
                                       const QString& failure, std::function<void()> success) {
  const auto call = manager_.update(QDBusObjectPath{profile}, settings);
  if (!call) {
    report(u"%1 : %2"_s.arg(failure, call.error().message()));
    return;
  }
  run(*call, failure, [this, profile, success = std::move(success)](const QDBusMessage&) {
    profiles_.remove(profile);  // sera relu
    refresh();
    if (success) success();
  });
}

void NetworkController::report(const QString& message) {
  error_ = message;
  emit errorChanged();
}

}  // namespace opela::settings
