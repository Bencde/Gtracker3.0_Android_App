#include "my_application.h"

// Creates the GTK application and enters its platform event loop.
int main(int argc, char** argv) {
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
