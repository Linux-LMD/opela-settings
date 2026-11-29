#include "bluetooth_controller.hpp"

#include <algorithm>
#include <chrono>

using namespace Qt::StringLiterals;
using namespace std::chrono_literals;

namespace opela::settings {

namespace {
// BlueZ signale chaque variation de signal : les actualisations sont regroupées.
constexpr auto RefreshDelay = 250ms;

int strength_of(const std::optional<qint16>& rssi) {
  if (!rssi) return 0;
  if (*rssi >= -60) return 3;
  return *rssi >= -75 ? 2 : 1;
}

// Les codes d'appairage gardent leurs zéros de tête.
QString six_digits(quint32 passkey) {
  return QString::number(passkey).rightJustified(6, u'0');
}

bool by_name(const BluetoothDeviceModel::Entry& left, const BluetoothDeviceModel::Entry& right) {
  const int order = QString::localeAwareCompare(left.name, right.name);
  return order != 0 ? order < 0 : left.path < right.path;
}
}  // namespace

BluetoothController::BluetoothController(QObject* parent) : QObject{parent} {
  refresh_timer_.setSingleShot(true);
  refresh_timer_.setInterval(RefreshDelay);
  connect(&refresh_timer_, &QTimer::timeout, this, &BluetoothController::refresh);

  connect(&agent_, &BluezAgent::adapterChanged, this, &BluetoothController::schedule_refresh);
  connect(&agent_, &BluezAgent::adapterRemoved, this, &BluetoothController::schedule_refresh);
  connect(&agent_, &BluezAgent::deviceChanged, this, &BluetoothController::schedule_refresh);
  connect(&agent_, &BluezAgent::deviceRemoved, this, &BluetoothController::schedule_refresh);
  connect(&agent_, &BluezAgent::operationFinished, this, &BluetoothController::finish_operation);

  // BlueZ n'interroge l'agent qu'après son enregistrement (refresh) : connecter avant.
  connect(&agent_, &BluezAgent::confirmationRequested, this,
          [this](const QDBusObjectPath& device, quint32 passkey) {
            ask(u"confirm"_s, device, six_digits(passkey));
          });
  connect(&agent_, &BluezAgent::authorizationRequested, this,
          [this](const QDBusObjectPath& device) { ask(u"authorize"_s, device); });
  connect(&agent_, &BluezAgent::serviceAuthorizationRequested, this,
          [this](const QDBusObjectPath& device) { ask(u"service"_s, device); });
  connect(&agent_, &BluezAgent::pinCodeRequested, this,
          [this](const QDBusObjectPath& device) { ask(u"pin"_s, device); });
  connect(&agent_, &BluezAgent::passkeyRequested, this,
          [this](const QDBusObjectPath& device) { ask(u"passkey"_s, device); });
  connect(&agent_, &BluezAgent::pinCodeDisplayed, this,
          [this](const QDBusObjectPath& device, const QString& code) {
            ask(u"display"_s, device, code);
          });
  connect(&agent_, &BluezAgent::passkeyDisplayed, this,
          [this](const QDBusObjectPath& device, quint32 passkey) {
            ask(u"display"_s, device, six_digits(passkey));
          });
  connect(&agent_, &BluezAgent::requestCanceled, this, &BluetoothController::on_request_canceled);
  connect(&agent_, &BluezAgent::released, this, [this] {
    session_adapter_.clear();
    operations_.clear();
    clear_request();
    schedule_refresh();
  });

  refresh();
}

BluetoothController::~BluetoothController() {
  // Échecs sans conséquence : BlueZ arrête de lui-même à la fermeture de l'application, et la
  // visibilité expire après son délai.
  if (discovery_requested_ && adapter_.powered) {
    static_cast<void>(agent_.stopDiscovery(adapter_.path));
  }
  if (made_visible_ && adapter_.powered) {
    static_cast<void>(agent_.setDiscoverable(adapter_.path, false));
  }
}

void BluetoothController::setShowUnnamed(bool show) {
  if (show == show_unnamed_) return;
  show_unnamed_ = show;
  emit showUnnamedChanged();
  refresh();
}

void BluetoothController::setPowered(bool powered) {
  if (!available()) return;
  clearError();
  check(agent_.setPowered(adapter_.path, powered),
        powered ? u"Impossible d'activer le Bluetooth"_s
                : u"Impossible de désactiver le Bluetooth"_s);
  refresh();
}

void BluetoothController::search() {
  if (!powered()) return;
  clearError();
  make_visible();
  start_discovery();
  schedule_refresh();
}

void BluetoothController::pair(const QString& device) {
  clearError();
  canceled_here_.remove(device);
  operations_.insert(device, u"Pair"_s);
  agent_.pair(QDBusObjectPath{device});
  refresh();
}

void BluetoothController::cancelPairing(const QString& device) {
  // Seul un appairage lancé ici se termine par un échec à passer sous silence.
  if (operations_.value(device) == u"Pair"_s) canceled_here_.insert(device);
  check(agent_.cancelPairing(QDBusObjectPath{device}), u"Impossible d'annuler l'appairage"_s);
}

void BluetoothController::connectDevice(const QString& device) {
  clearError();
  start_connect(device);
}

void BluetoothController::disconnectDevice(const QString& device) {
  clearError();
  operations_.insert(device, u"Disconnect"_s);
  agent_.disconnectDevice(QDBusObjectPath{device});
  refresh();
}

void BluetoothController::setTrusted(const QString& device, bool trusted) {
  clearError();
  check(agent_.setTrusted(QDBusObjectPath{device}, trusted),
        u"Impossible de modifier la connexion automatique"_s);
  refresh();
}

void BluetoothController::remove(const QString& device) {
  clearError();
  check(agent_.removeDevice(adapter_.path, QDBusObjectPath{device}),
        u"Impossible de supprimer l'appareil"_s);
  refresh();
}

bool BluetoothController::accept(const QString& code) {
  const QString kind = request_.value(u"kind"_s).toString();
  if (kind == u"pin"_s) {
    if (!agent_.providePinCode(code)) return false;
  } else if (kind == u"passkey"_s) {
    bool number = false;
    const uint passkey = code.toUInt(&number);
    if (!number || !agent_.providePasskey(passkey)) return false;
  } else if (kind != u"display"_s && kind != u"abandoned"_s) {
    // false : la demande n'attend plus, il n'y a plus qu'à la fermer.
    static_cast<void>(agent_.confirm());
  }
  clear_request();
  return true;
}

void BluetoothController::refuse() {
  const QString device = request_.value(u"devicePath"_s).toString();
  const QString kind = request_.value(u"kind"_s).toString();
  // Un code affiché n'attend pas de réponse : c'est l'appairage qu'il faut annuler.
  if (kind == u"display"_s) {
    cancelPairing(device);
  } else if (kind != u"abandoned"_s) {  // « abandoned » : il n'y a qu'à fermer
    if (operations_.value(device) == u"Pair"_s) canceled_here_.insert(device);
    static_cast<void>(agent_.reject());
  }
  clear_request();
}

void BluetoothController::clearError() {
  if (error_.isEmpty()) return;
  error_.clear();
  emit errorChanged();
}

void BluetoothController::start_connect(const QString& device) {
  operations_.insert(device, u"Connect"_s);
  agent_.connectDevice(QDBusObjectPath{device});
  refresh();
}

void BluetoothController::refresh() {
  refresh_timer_.stop();

  const auto adapters = agent_.adapters();
  service_running_ = adapters.has_value();
  adapter_ = adapters && !adapters->isEmpty() ? adapters->constFirst() : BluetoothAdapter{};

  if (service_running_ && !agent_.isRegistered()) {
    const auto registered = agent_.registerAgent();
    if (!registered && !agent_failed_) {
      report(u"Les demandes d'appairage ne pourront pas être traitées : %1"_s.arg(
          registered.error().message()));
    }
    agent_failed_ = !registered;
  }

  if (adapter_.powered) {
    start_session();
  } else {
    session_adapter_.clear();
    discovery_requested_ = false;
    made_visible_ = false;
  }

  QList<BluetoothDeviceModel::Entry> connected;
  QList<BluetoothDeviceModel::Entry> paired;
  QList<BluetoothDeviceModel::Entry> nearby;
  int unnamed = 0;
  names_.clear();

  const auto devices = service_running_ ? agent_.devices() : QList<BluetoothDevice>{};
  for (const BluetoothDevice& device : devices.value_or(QList<BluetoothDevice>{})) {
    if (device.adapter != adapter_.path) continue;
    const QString path = device.path.path();
    // Le nom vient de l'autre appareil : ramené à une ligne.
    const QString name = device.name.simplified();
    names_.insert(path, name);
    if (!adapter_.powered) continue;

    const BluetoothDeviceModel::Entry entry{
        .path = path,
        .name = name,
        .address = device.address,
        .type = device.icon,
        .operation = operations_.value(path),
        .battery = device.battery ? int{*device.battery} : -1,
        .strength = strength_of(device.rssi),
        .trusted = device.trusted,
    };
    const bool pairing = entry.operation == u"Pair"_s;
    if (device.connected && !pairing) {
      connected.append(entry);
    } else if (device.paired && !pairing) {
      paired.append(entry);
    } else if (!device.blocked && (device.rssi || pairing)) {
      // Sans signal, c'est un vieil appareil que BlueZ garde en mémoire.
      if (!device.named) ++unnamed;
      if (device.named || show_unnamed_ || pairing) nearby.append(entry);
    }
  }

  std::ranges::sort(connected, by_name);
  std::ranges::sort(paired, by_name);
  std::ranges::sort(nearby, by_name);
  connected_.update(connected);
  paired_.update(paired);
  nearby_.update(nearby);
  unnamed_count_ = unnamed;
  emit stateChanged();

  // Un code affiché devient inutile dès que l'appairage a abouti.
  if (request_.value(u"kind"_s).toString() == u"display"_s) {
    const QString device = request_.value(u"devicePath"_s).toString();
    const auto is_device = [&device](const auto& entry) { return entry.path == device; };
    if (std::ranges::any_of(connected, is_device) || std::ranges::any_of(paired, is_device)) {
      clear_request();
    }
  }
}

void BluetoothController::schedule_refresh() {
  // Ne pas relancer un délai en cours : sous un flot de signaux, il n'expirerait jamais.
  if (!refresh_timer_.isActive()) refresh_timer_.start();
}

void BluetoothController::start_session() {
  if (session_adapter_ == adapter_.path.path()) return;
  session_adapter_ = adapter_.path.path();
  make_visible();
  start_discovery();
  schedule_refresh();
}

void BluetoothController::make_visible() {
  if (adapter_.discoverable) return;
  made_visible_ = check(agent_.setDiscoverable(adapter_.path, true),
                        u"Impossible de rendre cet appareil visible"_s);
}

void BluetoothController::start_discovery() {
  const auto started = agent_.startDiscovery(adapter_.path);
  if (started) {
    discovery_requested_ = true;
  } else if (started.error().name() != u"org.bluez.Error.InProgress"_s) {
    report(u"Impossible de rechercher des appareils : %1"_s.arg(started.error().message()));
  }
}

void BluetoothController::ask(const QString& kind, const QDBusObjectPath& device,
                              const QString& code) {
  // Un appareil qui vient d'apparaître (appairage entrant) n'est pas encore connu.
  if (!names_.contains(device.path())) refresh();
  request_ = {{u"kind"_s, kind},
              {u"devicePath"_s, device.path()},
              {u"deviceName"_s, names_.value(device.path(), u"Appareil inconnu"_s)},
              {u"code"_s, code}};
  emit requestChanged();
}

void BluetoothController::clear_request() {
  if (request_.isEmpty()) return;
  request_.clear();
  emit requestChanged();
}

// L'appareil abandonne, ou BlueZ se lasse d'attendre la réponse.
void BluetoothController::on_request_canceled() {
  if (request_.isEmpty()) return;
  const QString device = request_.value(u"devicePath"_s).toString();
  // Agent libéré : c'est BlueZ qui s'arrête, pas l'appareil qui abandonne.
  if (!agent_.isRegistered() || canceled_here_.contains(device)) {
    clear_request();
  } else {
    ask(u"abandoned"_s, QDBusObjectPath{device});
  }
}

void BluetoothController::finish_operation(const QDBusObjectPath& device, const QString& method,
                                           const QDBusError& error) {
  const QString path = device.path();
  operations_.remove(path);
  if (method == u"Pair"_s && request_.value(u"devicePath"_s).toString() == path &&
      request_.value(u"kind"_s).toString() != u"abandoned"_s) {
    clear_request();
  }
  const bool canceled_here = method == u"Pair"_s && canceled_here_.remove(path);

  if (error.isValid()) {
    if (error.name() == u"org.bluez.Error.AuthenticationCanceled"_s) {
      if (!canceled_here) ask(u"abandoned"_s, device);
    } else if (!canceled_here) {
      const QString action = method == u"Pair"_s      ? u"d'appairer"_s
                             : method == u"Connect"_s ? u"de connecter"_s
                                                      : u"de déconnecter"_s;
      // L'appareil peut avoir disparu entre-temps : son nom n'est alors plus connu.
      const QString name = names_.contains(path) ? u"« %1 »"_s.arg(names_.value(path))
                                                 : u"l'appareil"_s;
      report(u"Impossible %1 %2 : %3"_s.arg(action, name, error.message()));
    }
  } else if (method == u"Pair"_s) {
    check(agent_.setTrusted(device, true), u"Impossible d'activer la connexion automatique"_s);
    start_connect(path);  // sans effacer une erreur signalée juste au-dessus
    return;
  }
  refresh();
}

void BluetoothController::report(const QString& message) {
  error_ = message;
  emit errorChanged();
}

bool BluetoothController::check(const std::expected<void, QDBusError>& result,
                                const QString& failure) {
  if (!result) report(u"%1 : %2"_s.arg(failure, result.error().message()));
  return result.has_value();
}

}  // namespace opela::settings
