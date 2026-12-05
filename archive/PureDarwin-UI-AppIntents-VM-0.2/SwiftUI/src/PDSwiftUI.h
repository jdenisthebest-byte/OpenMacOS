#ifndef PD_SWIFT_UI_H
#define PD_SWIFT_UI_H
#include "PDViewModel.h"

/* Runs the limited AppKit-backed source API. Never installs any framework. */
int pd_appkit_run(const char *title, const PDViewSpec *root, bool selfTest);
/* The optional handler runs only from the AppKit button's event path. */
typedef bool (*PDViewSubmitAction)(PDViewModel *model, void *context);
int pd_appkit_run_with_submit(const char *title, const PDViewSpec *root, bool selfTest,
                             PDViewSubmitAction action, void *context);
#endif
