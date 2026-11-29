#pragma once

#include <QDBusObjectPath>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include "bluetooth_device_model.hpp"
#include "opela/agents/bluez_agent.hpp"

namespace opela::settings {

// État du Bluetooth pour la page « Bluetooth et appareils ». L'objet vit autant que la page : tant
// qu'il existe, la machine recherche des appareils, est visible et répond aux demandes d'appairage.
class BluetoothController : public QObject {
  Q_OBJECT
  QML_ELEMENT
  Q_PROPERTY(bool serviceRunning READ serviceRunning NOTIFY stateChanged)
  Q_PROPERTY(bool available READ available NOTIFY stateChanged)  // un adaptateur est présent
  Q_PROPERTY(bool powered READ powered NOTIFY stateChanged)
  Q_PROPERTY(bool discoverable READ discoverable NOTIFY stateChanged)
  Q_PROPERTY(bool scanning READ scanning NOTIFY stateChanged)
  Q_PROPERTY(QString adapterName READ adapterName NOTIFY stateChanged)
  Q_PROPERTY(int unnamedCount READ unnamedCount NOTIFY stateChanged)
  Q_PROPERTY(bool showUnnamed READ showUnnamed WRITE setShowUnnamed NOTIFY showUnnamedChanged)
  Q_PROPERTY(opela::settings::BluetoothDeviceModel* connectedDevices READ connectedDevices CONSTANT)
  Q_PROPERTY(opela::settings::BluetoothDeviceModel* pairedDevices READ pairedDevices CONSTANT)
  Q_PROPERTY(opela::settings::BluetoothDeviceModel* nearbyDevices READ nearbyDevices CONSTANT)
  // Demande d'appairage à présenter, vide s'il n'y en a pas : kind (« confirm », « authorize »,
  // « service », « pin », « passkey », « display », ou « abandoned » : l'appairage a été interrompu
  // sans que l'utilisateur le demande), devicePath, deviceName et code.
  Q_PROPERTY(QVariantMap request READ request NOTIFY requestChanged)
  Q_PROPERTY(QString error READ error NOTIFY errorChanged)  // vide si tout va bien

 public:
  explicit BluetoothController(QObject* parent = nullptr);
  // Arrête la recherche et rend la machine invisible si c'est cette page qui l'avait rendue visible.
  ~BluetoothController() override;

  [[nodiscard]] bool serviceRunning() const noexcept { return service_running_; }
  [[nodiscard]] bool available() const noexcept { return !adapter_.path.path().isEmpty(); }
  [[nodiscard]] bool powered() const noexcept { return adapter_.powered; }
  [[nodiscard]] bool discoverable() const noexcept { return adapter_.discoverable; }
  [[nodiscard]] bool scanning() const noexcept { return adapter_.discovering; }
  [[nodiscard]] QString adapterName() const { return adapter_.name; }
  [[nodiscard]] int unnamedCount() const noexcept { return unnamed_count_; }
  [[nodiscard]] bool showUnnamed() const noexcept { return show_unnamed_; }
  void setShowUnnamed(bool show);
  [[nodiscard]] BluetoothDeviceModel* connectedDevices() noexcept { return &connected_; }
  [[nodiscard]] BluetoothDeviceModel* pairedDevices() noexcept { return &paired_; }
  [[nodiscard]] BluetoothDeviceModel* nearbyDevices() noexcept { return &nearby_; }
  [[nodiscard]] QVariantMap request() const { return request_; }
  [[nodiscard]] QString error() const { return error_; }

  Q_INVOKABLE void setPowered(bool powered);
  Q_INVOKABLE void search();  // rend la machine visible et relance la recherche
  Q_INVOKABLE void pair(const QString& device);  // puis fait confiance et connecte
  Q_INVOKABLE void cancelPairing(const QString& device);
  Q_INVOKABLE void connectDevice(const QString& device);
  Q_INVOKABLE void disconnectDevice(const QString& device);
  Q_INVOKABLE void setTrusted(const QString& device, bool trusted);
  Q_INVOKABLE void remove(const QString& device);
  // « code » ne sert qu'aux demandes « pin » et « passkey » ; false s'il est invalide.
  Q_INVOKABLE bool accept(const QString& code = {});
  Q_INVOKABLE void refuse();
  Q_INVOKABLE void clearError();

 signals:
  void stateChanged();
  void showUnnamedChanged();
  void requestChanged();
  void errorChanged();

 private:
  void refresh();
  void schedule_refresh();
  void start_session();
  void make_visible();
  void start_discovery();
  void start_connect(const QString& device);
  void ask(const QString& kind, const QDBusObjectPath& device, const QString& code = {});
  void clear_request();
  void on_request_canceled();
  void finish_operation(const QDBusObjectPath& device, const QString& method,
                        const QDBusError& error);
  void report(const QString& message);
  bool check(const std::expected<void, QDBusError>& result, const QString& failure);

  BluetoothDeviceModel connected_;
  BluetoothDeviceModel paired_;
  BluetoothDeviceModel nearby_;
  BluetoothAdapter adapter_;
  QHash<QString, QString> names_;       // chemin -> nom
  QHash<QString, QString> operations_;  // chemin -> opération en cours
  QSet<QString> canceled_here_;         // appairages refusés ou annulés ici : échec attendu
  QVariantMap request_;
  QString error_;
  QString session_adapter_;  // adaptateur allumé sur lequel la recherche a été lancée
  QTimer refresh_timer_;
  int unnamed_count_{0};
  bool service_running_{false};
  bool show_unnamed_{false};
  bool made_visible_{false};
  bool discovery_requested_{false};
  bool agent_failed_{false};
  BluezAgent agent_;  // en dernier : détruit en premier, avant ce que ses signaux utilisent
};

}  // namespace opela::settings
