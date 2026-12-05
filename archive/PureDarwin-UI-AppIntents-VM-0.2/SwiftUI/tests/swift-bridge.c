#include "../src/PDSwiftUI.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

/* Linux fixture asserts that a Swift source view produces the real renderer's
 * exact C tree. It does not simulate or test AppKit. */
int pd_appkit_run(const char *title, const PDViewSpec *root, bool selfTest) {
    assert(selfTest && !strcmp(title, "UI fixture"));
    assert(root->kind == PD_VSTACK && root->childCount == 3);
    const PDViewSpec *body = root->children;
    assert(body[0].kind == PD_LABEL && !strcmp(body[0].title, "Enter text"));
    assert(body[1].kind == PD_HSTACK && body[1].childCount == 2);
    assert(body[1].children[0].kind == PD_TEXT_FIELD &&
           !strcmp(body[1].children[0].title, "café"));
    assert(body[1].children[1].kind == PD_BUTTON &&
           !strcmp(body[1].children[1].title, "Update"));
    assert(body[2].kind == PD_OUTPUT && body[2].childCount == 0);
    puts("PD_SWIFTUI_SWIFT_BRIDGE_OK");
    return 0;
}
