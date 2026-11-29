import QtQuick
import Opela.Settings

SettingsPage {
    SettingsCard {
        SettingsRow {
            icon: Icons.about
            title: "Opela " + Qt.application.version
            subtitle: "Environnement de bureau Wayland."
        }
    }
}
