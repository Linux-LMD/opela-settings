#pragma once

#include <QByteArray>
#include <QString>
#include <QVariantMap>

#include "opela/network/network_manager.hpp"

namespace opela::settings::ip {

// Formulaire IP d'un profil : pour chaque famille « ipv4 » et « ipv6 », les entrées <famille>Method
// (« auto », « manual », « disabled »...), <famille>Address, <famille>Prefix, <famille>Gateway et
// <famille>Dns (adresses séparées par des virgules ; vide = automatiques).
[[nodiscard]] QVariantMap read_form(const opela::network::Settings& profile);

// Reporte dans le profil les seules familles modifiées par rapport à read_form(profile).
// Retourne un message d'erreur, vide si tout est valide (sinon le profil est inchangé).
[[nodiscard]] QString write_form(opela::network::Settings& profile, const QVariantMap& form);

// Forme abrégée d'une adresse IPv6 de 16 octets ; vide si la taille ne convient pas.
[[nodiscard]] QString format_ipv6(const QByteArray& address);

}  // namespace opela::settings::ip
