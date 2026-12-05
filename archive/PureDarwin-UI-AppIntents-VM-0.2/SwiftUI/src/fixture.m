#import "PDSwiftUI.h"
#include <stdio.h>
#include <string.h>

int main(int argc, char *argv[]) {
    if (argc > 2 || (argc == 2 && strcmp(argv[1], "--self-test"))) {
        puts("usage: pd-swiftui-fixture [--self-test]");
        return 64;
    }
    const PDViewSpec controls[] = {
        { PD_TEXT_FIELD, "", NULL, 0 }, { PD_BUTTON, "Update", NULL, 0 }
    };
    const PDViewSpec body[] = {
        { PD_LABEL, "Enter text, then select Update", NULL, 0 },
        { PD_HSTACK, NULL, controls, 2 },
        { PD_OUTPUT, "", NULL, 0 }
    };
    const PDViewSpec root = { PD_VSTACK, NULL, body, 3 };
    return pd_appkit_run("PureDarwin source UI fixture", &root, argc == 2);
}
