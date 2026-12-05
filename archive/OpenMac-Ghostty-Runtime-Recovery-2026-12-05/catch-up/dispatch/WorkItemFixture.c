#include <stdio.h>
void pd_exercise_work_item(void (^block)(void));
int main(void) {
    __block int delivered = 0;
    pd_exercise_work_item(^{ ++delivered; });
    puts(delivered == 1 ? "PD_DISPATCH_WORK_ITEM_PASS" : "PD_DISPATCH_WORK_ITEM_FAIL");
    return delivered != 1;
}
