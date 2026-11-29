#include "keyed_list_model.hpp"

#include <algorithm>

using namespace Qt::StringLiterals;

namespace opela::settings {

namespace {
QString key_of(const QVariantMap& item) { return item.value(u"key"_s).toString(); }
}  // namespace

int KeyedListModel::rowCount(const QModelIndex& parent) const {
  return parent.isValid() ? 0 : count();
}

QVariant KeyedListModel::data(const QModelIndex& index, int role) const {
  if (!checkIndex(index, CheckIndexOption::IndexIsValid)) return {};
  const QVariantMap& item = items_.at(index.row());
  if (role == KeyRole) return key_of(item);
  if (role == ItemRole) return item;
  return {};
}

QHash<int, QByteArray> KeyedListModel::roleNames() const {
  return {{KeyRole, "key"}, {ItemRole, "item"}};
}

void KeyedListModel::update(const QList<QVariantMap>& items) {
  const int before = count();

  for (int row = count() - 1; row >= 0; --row) {
    const QString key = key_of(items_.at(row));
    if (std::ranges::none_of(items, [&key](const auto& item) { return key_of(item) == key; })) {
      beginRemoveRows({}, row, row);
      items_.removeAt(row);
      endRemoveRows();
    }
  }

  for (int row = 0; row < items.size(); ++row) {
    const QVariantMap& wanted = items.at(row);
    int found = row;
    while (found < count() && key_of(items_.at(found)) != key_of(wanted)) ++found;

    if (found == count()) {
      beginInsertRows({}, row, row);
      items_.insert(row, wanted);
      endInsertRows();
      continue;
    }
    if (found != row) {
      beginMoveRows({}, found, found, {}, row);
      items_.move(found, row);
      endMoveRows();
    }
    if (items_.at(row) != wanted) {
      items_[row] = wanted;
      emit dataChanged(index(row), index(row), {ItemRole});
    }
  }

  if (count() != before) emit countChanged();
}

}  // namespace opela::settings
