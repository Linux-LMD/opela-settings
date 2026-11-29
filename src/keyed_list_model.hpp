#pragma once

#include <QAbstractListModel>
#include <QList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

namespace opela::settings {

// Liste d'éléments identifiés par leur entrée « key », exposés au QML par les rôles « key » et
// « item ». update() ne signale que les différences : les lignes affichées, le focus et les saisies
// en cours survivent aux actualisations.
class KeyedListModel : public QAbstractListModel {
  Q_OBJECT
  QML_ANONYMOUS
  Q_PROPERTY(int count READ count NOTIFY countChanged)

 public:
  enum Role { KeyRole = Qt::UserRole + 1, ItemRole };

  using QAbstractListModel::QAbstractListModel;

  [[nodiscard]] int rowCount(const QModelIndex& parent = {}) const override;
  [[nodiscard]] QVariant data(const QModelIndex& index, int role) const override;
  [[nodiscard]] QHash<int, QByteArray> roleNames() const override;
  [[nodiscard]] int count() const { return static_cast<int>(items_.size()); }

  // Les clés doivent être uniques.
  void update(const QList<QVariantMap>& items);

 signals:
  void countChanged();

 private:
  QList<QVariantMap> items_;
};

}  // namespace opela::settings
