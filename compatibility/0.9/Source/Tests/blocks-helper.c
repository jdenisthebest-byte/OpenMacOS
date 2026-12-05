#include "Block_private.h"
#include <stdio.h>

static unsigned copies, disposals;

static void copy(void *newBlock, const void *oldBlock) {
    if (newBlock != oldBlock) copies++;
}

static void dispose(const void *block) {
    if (block) disposals++;
}

int main(void) {
    struct {
        struct Block_descriptor_1 size;
        struct Block_descriptor_2 helpers;
    } descriptor = {{0, sizeof(struct Block_layout)}, {NULL, dispose}};
    struct Block_layout block = {0};
    block.isa = _NSConcreteStackBlock;
    block.flags = BLOCK_HAS_COPY_DISPOSE;
    block.descriptor = &descriptor.size;

    struct Block_layout *first = _Block_copy(&block);
    if (!first || first == &block) return 1;
    _Block_release(first);
    if (copies || disposals != 1) return 1;

    descriptor.helpers.copy = copy;
    descriptor.helpers.dispose = NULL;
    struct Block_layout *second = _Block_copy(&block);
    if (!second || second == &block) return 1;
    _Block_release(second);
    if (copies != 1 || disposals != 1) return 1;
    puts("PD_BLOCK_HELPERS_PASS optional copy and dispose callbacks");
    return 0;
}
