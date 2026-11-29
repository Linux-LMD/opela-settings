#include "opela/ui/application.hpp"

int main(const int argc, char* argv[]) {
  return opela::ui::run_application(argc, argv,
                                    {.id = QStringLiteral("opela-settings"),
                                     .display_name = QStringLiteral("Réglages"),
                                     .qml_module = QStringLiteral("Opela.Settings")});
}
