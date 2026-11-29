#include "bluetooth_device_model.hpp"

#include <algorithm>

namespace opela::settings {

int BluetoothDeviceModel::rowCount(const QModelIndex& parent) const {
  return parent.isValid() ? 0 : count();
}

QVariant BluetoothDeviceModel::data(const QModelIndex& index, int role) const {
  if (!checkIndex(index, CheckIndexOption::IndexIsValid)) return {};
  const Entry& entry = entries_.at(index.row());
  switch (role) {
    case PathRole:
      return entry.path;
    case NameRole:
      return entry.name;
    case AddressRole:
      return entry.address;
    case TypeRole:
      return entry.type;
    case OperationRole:
      return entry.operation;
    case BatteryRole:
      return entry.battery;
    case StrengthRole:
      return entry.strength;
    case TrustedRole:
      return entry.trusted;
    default:
      return {};
  }
}

QHash<int, QByteArray> BluetoothDeviceModel::roleNames() const {
  return {{PathRole, "devicePath"},    {NameRole, "name"},
          {AddressRole, "address"},    {TypeRole, "type"},
          {OperationRole, "operation"}, {BatteryRole, "battery"},
          {StrengthRole, "strength"},  {TrustedRole, "trusted"}};
}

void BluetoothDeviceModel::update(const QList<Entry>& entries) {
  const int before = count();

  // Retire les appareils disparus.
  for (int row = count() - 1; row >= 0; --row) {
    const QString& path = entries_.at(row).path;
    if (std::ranges::none_of(entries, [&path](const Entry& e) { return e.path == path; })) {
      beginRemoveRows({}, row, row);
      entries_.removeAt(row);
      endRemoveRows();
    }
  }

  // Place chaque appareil à son rang : insertion, déplacement puis mise à jour.
  for (int row = 0; row < entries.size(); ++row) {
    const Entry& wanted = entries.at(row);
    int found = row;
    while (found < count() && entries_.at(found).path != wanted.path) ++found;

    if (found == count()) {
      beginInsertRows({}, row, row);
      entries_.insert(row, wanted);
      endInsertRows();
      continue;
    }
    if (found != row) {
      beginMoveRows({}, found, found, {}, row);
      entries_.move(found, row);
      endMoveRows();
    }
    if (entries_.at(row) != wanted) {
      entries_[row] = wanted;
      emit dataChanged(index(row), index(row));
    }
  }

  if (count() != before) emit countChanged();
}

}  // namespace opela::settings
