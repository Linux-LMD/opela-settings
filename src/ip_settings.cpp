#include "ip_settings.hpp"

#include <arpa/inet.h>

#include <QRegularExpression>
#include <QStringList>
#include <array>
#include <bit>
#include <cstring>
#include <optional>

using namespace Qt::StringLiterals;
using opela::network::DataList;
using opela::network::Settings;

namespace opela::settings::ip {

namespace {
using Bytes = std::array<unsigned char, 16>;

std::optional<Bytes> parse_address(const QString& text, int family) {
  Bytes bytes{};
  if (inet_pton(family, text.toLatin1().constData(), bytes.data()) != 1) return std::nullopt;
  return bytes;
}

// « 24 » ou, en IPv4, « 255.255.255.0 ».
std::optional<uint> parse_prefix(const QString& text, int family) {
  bool number = false;
  const uint prefix = text.toUInt(&number);
  const uint longest = family == AF_INET ? 32 : 128;
  if (number) {
    return prefix >= 1 && prefix <= longest ? std::optional{prefix} : std::nullopt;
  }
  const auto mask = family == AF_INET ? parse_address(text, family) : std::nullopt;
  if (!mask) return std::nullopt;
  uint32_t value = 0;
  std::memcpy(&value, mask->data(), sizeof value);
  value = ntohl(value);
  const int ones = std::countl_one(value);
  // Les bits à 1 doivent se suivre.
  if (ones == 0 || std::popcount(value) != ones) return std::nullopt;
  return static_cast<uint>(ones);
}

QStringList split_list(const QString& text) {
  static const QRegularExpression separators{u"[,;\\s]+"_s};
  return text.split(separators, Qt::SkipEmptyParts);
}

QString format_address(const void* bytes, int family) {
  std::array<char, INET6_ADDRSTRLEN> text{};
  if (!inet_ntop(family, bytes, text.data(), text.size())) return {};
  return QString::fromLatin1(text.data());
}

QString read_dns(const QVariantMap& section, int family) {
  QStringList servers;
  if (family == AF_INET) {
    // Chaque entier contient les quatre octets de l'adresse, dans l'ordre du réseau.
    for (const uint server : section.value(u"dns"_s).value<QList<uint>>()) {
      servers.append(format_address(&server, family));
    }
  } else {
    for (const QByteArray& server : section.value(u"dns"_s).value<QByteArrayList>()) {
      if (server.size() == 16) servers.append(format_address(server.constData(), family));
    }
  }
  return servers.join(u", "_s);
}

QString write_family(QVariantMap& section, const QString& name, int family,
                     const QVariantMap& form) {
  const QString label = family == AF_INET ? u"IPv4"_s : u"IPv6"_s;
  const auto field = [&](QLatin1StringView suffix) {
    return form.value(name + suffix).toString().trimmed();
  };
  const QString method = field("Method"_L1);
  if (method.isEmpty()) return u"%1 : choisissez un mode."_s.arg(label);
  section.insert(u"method"_s, method);

  if (method == u"manual"_s) {
    const QString address = field("Address"_L1);
    if (!parse_address(address, family)) return u"%1 : adresse invalide."_s.arg(label);
    const auto prefix = parse_prefix(field("Prefix"_L1), family);
    if (!prefix) return u"%1 : longueur de préfixe ou masque invalide."_s.arg(label);
    const QString gateway = field("Gateway"_L1);
    if (!gateway.isEmpty() && !parse_address(gateway, family)) {
      return u"%1 : passerelle invalide."_s.arg(label);
    }
    // Seule la première adresse est modifiée : les suivantes sont conservées.
    DataList addresses = section.value(u"address-data"_s).value<DataList>();
    const QVariantMap first{{u"address"_s, address}, {u"prefix"_s, QVariant::fromValue(*prefix)}};
    if (addresses.isEmpty()) {
      addresses.append(first);
    } else {
      addresses[0] = first;
    }
    section.insert(u"address-data"_s, QVariant::fromValue(addresses));
    if (gateway.isEmpty()) {
      section.remove(u"gateway"_s);
    } else {
      section.insert(u"gateway"_s, gateway);
    }
  } else {
    section.remove(u"address-data"_s);
    section.remove(u"gateway"_s);
  }

  section.remove(u"dns"_s);
  section.remove(u"dns-data"_s);
  section.remove(u"ignore-auto-dns"_s);
  if (method != u"auto"_s && method != u"manual"_s) return {};

  const QStringList servers = split_list(field("Dns"_L1));
  if (servers.isEmpty()) return {};
  QList<uint> ipv4;
  QByteArrayList ipv6;
  for (const QString& server : servers) {
    const auto bytes = parse_address(server, family);
    if (!bytes) return u"%1 : serveur DNS invalide « %2 »."_s.arg(label, server);
    if (family == AF_INET) {
      uint32_t value = 0;
      std::memcpy(&value, bytes->data(), sizeof value);
      ipv4.append(value);
    } else {
      ipv6.append(QByteArray{reinterpret_cast<const char*>(bytes->data()), 16});
    }
  }
  section.insert(u"dns"_s,
                 family == AF_INET ? QVariant::fromValue(ipv4) : QVariant::fromValue(ipv6));
  section.insert(u"ignore-auto-dns"_s, true);
  return {};
}
}  // namespace

QString format_ipv6(const QByteArray& address) {
  return address.size() == 16 ? format_address(address.constData(), AF_INET6) : QString{};
}

QVariantMap read_form(const Settings& profile) {
  QVariantMap form;
  for (const auto& [name, family] :
       {std::pair{u"ipv4"_s, AF_INET}, std::pair{u"ipv6"_s, AF_INET6}}) {
    const QVariantMap section = profile.value(name);
    const DataList addresses = section.value(u"address-data"_s).value<DataList>();
    const QVariantMap first = addresses.value(0);
    form.insert(name + u"Method"_s, section.value(u"method"_s, u"auto"_s).toString());
    form.insert(name + u"Address"_s, first.value(u"address"_s).toString());
    form.insert(name + u"Prefix"_s,
                first.contains(u"prefix"_s) ? first.value(u"prefix"_s).toString()
                : family == AF_INET         ? u"24"_s
                                            : u"64"_s);
    form.insert(name + u"Gateway"_s, section.value(u"gateway"_s).toString());
    form.insert(name + u"Dns"_s, read_dns(section, family));
  }
  return form;
}

QString write_form(Settings& profile, const QVariantMap& form) {
  const QVariantMap original = read_form(profile);
  Settings result = profile;
  for (const auto& [name, family] :
       {std::pair{u"ipv4"_s, AF_INET}, std::pair{u"ipv6"_s, AF_INET6}}) {
    bool changed = false;
    for (const QLatin1StringView suffix :
         {"Method"_L1, "Address"_L1, "Prefix"_L1, "Gateway"_L1, "Dns"_L1}) {
      const QString key = name + suffix;
      changed = changed || form.value(key).toString() != original.value(key).toString();
    }
    if (!changed) continue;
    const QString error = write_family(result[name], name, family, form);
    if (!error.isEmpty()) return error;
  }
  profile = result;
  return {};
}

}  // namespace opela::settings::ip
