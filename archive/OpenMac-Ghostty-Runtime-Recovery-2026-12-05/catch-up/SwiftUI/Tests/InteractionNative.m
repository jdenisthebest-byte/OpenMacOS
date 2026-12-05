#import "../Sources/InteractionBackend.m"
#include <stdio.h>
static void report(void *context,int32_t entered) {
    int *values=context;
    values[entered?0:1]++;
}
int main(void) {
    @autoreleasepool {
        NSView *v=pd_sui_interaction_create();
        [v setFrame:NSMakeRect(0,0,100,100)];
        const PDSUIPathElement shape[]={{.kind=0,.x=10,.y=10},{.kind=1,.x=90,.y=10},
            {.kind=1,.x=50,.y=90},{.kind=3}};
        pd_sui_interaction_shape(v,shape,4,0);
        if(pd_sui_interaction_probe(v,50,50)!=1 || pd_sui_interaction_probe(v,5,5)!=0)return 1;
        int values[]={0,0};
        pd_sui_interaction_hover(v,values,report);
        pd_sui_interaction_test_hover(v,1);pd_sui_interaction_test_hover(v,1);
        pd_sui_interaction_test_hover(v,0);pd_sui_interaction_test_hover(v,0);
        pd_sui_interaction_hover(v,NULL,NULL);
        pd_sui_interaction_test_hover(v,1);
        printf("PD_INTERACTION enters=%d exits=%d\n",values[0],values[1]);
        if(values[0]!=1 || values[1]!=1)return 2;
        puts("PD_SWIFTUI_NATIVE_HIT_HOVER_PASS");
        return 0;
    }
}
