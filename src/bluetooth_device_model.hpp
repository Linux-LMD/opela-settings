#pragma once

#include <QAbstractListModel>
#include <QList>
#include <QString>
#include <QtQml/qqmlregistration.h>

namespace opela::settings {

// Une liste d'appareils Bluetooth. update() ne signale que les différences : les lignes affichées
// (et le focus clavier) survivent aux actualisations fréquentes pendant la recherche.
class BluetoothDeviceModel : public QAbstractListModel {
  Q_OBJECT
  QML_ANONYMOUS
  Q_PROPERTY(int count READ count NOTIFY countChanged)

 public:
  struct Entry {
    QString path;
    QString name;
    QString address;
    QString type;       // nom d'icône freedesktop, ex. « audio-headset »
    QString operation;  // « Pair », « Connect », « Disconnect » ou vide
    int battery = -1;   // en %, -1 si inconnue
    int strength = 0;   // 1 faible, 2 moyen, 3 fort, 0 hors recherche
    bool trusted = false;

    bool operator==(const Entry&) const = default;
  };

  enum Role {
    PathRole = Qt::UserRole + 1,
    NameRole,
    AddressRole,
    TypeRole,
    OperationRole,
    BatteryRole,
    StrengthRole,
    TrustedRole,
  };

  using QAbstractListModel::QAbstractListModel;

  [[nodiscard]] int rowCount(const QModelIndex& parent = {}) const override;
  [[nodiscard]] QVariant data(const QModelIndex& index, int role) const override;
  [[nodiscard]] QHash<int, QByteArray> roleNames() const override;
  [[nodiscard]] int count() const { return static_cast<int>(entries_.size()); }

  // Les chemins doivent être uniques.
  void update(const QList<Entry>& entries);

 signals:
  void countChanged();

 private:
  QList<Entry> entries_;
};

}  // namespace opela::settings
