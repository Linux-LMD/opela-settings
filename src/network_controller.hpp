#pragma once

#include <QDBusPendingCall>
#include <QHash>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>
#include <functional>

#include "keyed_list_model.hpp"
#include "opela/network/network_manager.hpp"

namespace opela::settings {

// État du réseau pour la page « Réseau et Internet » (NetworkManager). L'objet vit autant que la
// page ; tant qu'il existe, les réseaux Wi-Fi sont recherchés régulièrement.
class NetworkController : public QObject {
  Q_OBJECT
  QML_ELEMENT
  Q_PROPERTY(bool serviceRunning READ serviceRunning NOTIFY stateChanged)
  Q_PROPERTY(bool networkingEnabled READ networkingEnabled NOTIFY stateChanged)
  Q_PROPERTY(bool wifiPresent READ wifiPresent NOTIFY stateChanged)
  Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY stateChanged)
  Q_PROPERTY(bool wifiBlocked READ wifiBlocked NOTIFY stateChanged)  // interrupteur matériel, rfkill
  Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
  // « full », « portal » (page de connexion), « limited », « none » ou « unknown ».
  Q_PROPERTY(QString connectivity READ connectivity NOTIFY stateChanged)
  Q_PROPERTY(QString primary READ primary NOTIFY stateChanged)  // connexion principale, vide sinon
  Q_PROPERTY(QVariantList wifiAdapters READ wifiAdapters NOTIFY stateChanged)  // { value, label }
  // Carte Wi-Fi dont les réseaux sont listés.
  Q_PROPERTY(QString wifiAdapter READ wifiAdapter WRITE setWifiAdapter NOTIFY stateChanged)
  // Éléments : voir ethernet_item(), network_item(), saved_item() et vpn_item().
  Q_PROPERTY(opela::settings::KeyedListModel* ethernet READ ethernet CONSTANT)
  Q_PROPERTY(opela::settings::KeyedListModel* networks READ networks CONSTANT)
  Q_PROPERTY(opela::settings::KeyedListModel* savedNetworks READ savedNetworks CONSTANT)
  Q_PROPERTY(opela::settings::KeyedListModel* vpns READ vpns CONSTANT)
  // Saisie attendue, vide s'il n'y en a pas : kind (« password », « enterprise » ou « hidden »),
  // title, security et message (raison d'un nouvel essai).
  Q_PROPERTY(QVariantMap prompt READ prompt NOTIFY promptChanged)
  Q_PROPERTY(QString error READ error NOTIFY errorChanged)

 public:
  explicit NetworkController(QObject* parent = nullptr);

  [[nodiscard]] bool serviceRunning() const noexcept { return service_running_; }
  [[nodiscard]] bool networkingEnabled() const noexcept { return networking_enabled_; }
  [[nodiscard]] bool wifiPresent() const { return !wifi_adapters_.isEmpty(); }
  [[nodiscard]] bool wifiEnabled() const noexcept { return wifi_enabled_; }
  [[nodiscard]] bool wifiBlocked() const noexcept { return wifi_blocked_; }
  [[nodiscard]] bool scanning() const noexcept { return scanning_; }
  [[nodiscard]] QString connectivity() const { return connectivity_; }
  [[nodiscard]] QString primary() const { return primary_; }
  [[nodiscard]] QVariantList wifiAdapters() const { return wifi_adapters_; }
  [[nodiscard]] QString wifiAdapter() const { return wifi_adapter_; }
  void setWifiAdapter(const QString& device);
  [[nodiscard]] KeyedListModel* ethernet() noexcept { return &ethernet_; }
  [[nodiscard]] KeyedListModel* networks() noexcept { return &networks_; }
  [[nodiscard]] KeyedListModel* savedNetworks() noexcept { return &saved_; }
  [[nodiscard]] KeyedListModel* vpns() noexcept { return &vpns_; }
  [[nodiscard]] QVariantMap prompt() const { return prompt_; }
  [[nodiscard]] QString error() const { return error_; }

  Q_INVOKABLE void setNetworkingEnabled(bool enabled);
  Q_INVOKABLE void setWifiEnabled(bool enabled);
  Q_INVOKABLE void scan();
  Q_INVOKABLE void connectWifi(const QString& key);  // demande un mot de passe si nécessaire
  // « profile » vide : le profil de l'appareil, créé au besoin.
  Q_INVOKABLE void connectEthernet(const QString& device, const QString& profile = {});
  Q_INVOKABLE void disconnectDevice(const QString& device);
  Q_INVOKABLE void forget(const QString& profile);
  Q_INVOKABLE void setAutoconnect(const QString& profile, bool enabled);
  Q_INVOKABLE void setMetered(const QString& profile, bool metered);
  Q_INVOKABLE void setVpnActive(const QString& profile, bool active);
  Q_INVOKABLE void askHiddenNetwork();
  // Répond à « prompt » : password, identity, method (« peap » ou « ttls »), domain, ssid et
  // security selon le cas. Retourne un message d'erreur, vide si la saisie est acceptée.
  Q_INVOKABLE QString submit(const QVariantMap& values);
  Q_INVOKABLE void cancelPrompt();
  // Voir ip_settings.hpp ; « profile » vide pour un port sans profil.
  Q_INVOKABLE QVariantMap ipForm(const QString& profile);
  Q_INVOKABLE QString applyIp(const QString& profile, const QString& device,
                              const QVariantMap& form);
  Q_INVOKABLE void clearError();

 signals:
  void stateChanged();
  void scanningChanged();
  void promptChanged();
  void errorChanged();

 private:
  struct Profile {
    QString path;
    opela::network::Settings settings;
    [[nodiscard]] QString value(const QString& section, const QString& key) const;
  };
  // Un réseau Wi-Fi, visible, saisi à la main ou en cours de connexion.
  struct Network {
    QString device{};
    QString access_point{QStringLiteral("/")};
    QString profile{};
    QString name{};
    QByteArray ssid{};
    QString security{};  // « open », « owe », « wep », « wpa », « sae » ou « enterprise »
    bool hidden = false;
  };
  // Connexion demandée ici, dont le résultat est attendu.
  struct Pending {
    Network network;  // pour l'Ethernet : seuls « device » et « name » servent
    QString created{};  // UUID du profil créé pour cet essai, à supprimer s'il échoue
  };

  void refresh();
  void schedule_refresh();
  void read_profiles(const opela::network::Objects& objects);
  [[nodiscard]] QVariantMap ethernet_item(const opela::network::Objects& objects,
                                          const QString& device) const;
  [[nodiscard]] QList<QVariantMap> network_items(const opela::network::Objects& objects);
  [[nodiscard]] QList<QVariantMap> saved_items() const;
  [[nodiscard]] QList<QVariantMap> vpn_items(const opela::network::Objects& objects) const;
  void connect_network(const Network& network, const opela::network::Settings& security);
  [[nodiscard]] opela::network::Settings new_profile(const QString& name, const QString& type);
  void ask(const QString& kind, const Network& network, const QString& message = {});
  void abandon_pending(const QString& device);
  void remove_created(const QString& uuid);
  void on_device_state(const QDBusObjectPath& device, uint state, uint reason);
  void on_active_state(const QDBusObjectPath& active, uint state, uint reason);
  void run(const QDBusPendingCall& call, const QString& failure,
           std::function<void(const QDBusMessage&)> success = {},
           std::function<void()> failed = {});
  void update_profile(const QString& profile, const opela::network::Settings& settings,
                      const QString& failure, std::function<void()> success = {});
  void report(const QString& message);

  opela::network::NetworkManager manager_;
  KeyedListModel ethernet_;
  KeyedListModel networks_;
  KeyedListModel saved_;
  KeyedListModel vpns_;
  QHash<QString, Profile> profiles_;       // chemin -> profil
  QHash<QString, Network> visible_;        // clé -> réseau affiché
  QHash<QString, QString> interfaces_;     // appareil -> nom d'interface
  QHash<QString, QString> active_;         // profil -> connexion active
  QHash<QString, uint> device_states_;     // appareil -> NMDeviceState
  QHash<QString, QString> device_profile_; // appareil -> profil actif
  QHash<QString, Pending> pending_;        // appareil -> connexion attendue
  QHash<QString, QString> pending_vpns_;   // connexion active -> nom
  QHash<QString, qlonglong> last_scans_;   // appareil Wi-Fi -> date de la dernière recherche
  Network prompt_network_;
  QVariantMap prompt_;
  QVariantList wifi_adapters_;
  QString wifi_adapter_;
  QString connectivity_;
  QString primary_;
  QString error_;
  QTimer refresh_timer_;
  QTimer scan_timer_;      // relance périodique
  QTimer scanning_timer_;  // durée maximale de l'indicateur de recherche
  bool service_running_{false};
  bool networking_enabled_{false};
  bool wifi_enabled_{false};
  bool wifi_blocked_{false};
  bool scanning_{false};
};

}  // namespace opela::settings
