#import "../Sources/NotificationActions.h"
#import <dispatch/dispatch.h>
#include <stdio.h>
#include <unistd.h>

int main(void) {
    @autoreleasepool {
        NSMutableString *title=[NSMutableString stringWithString:@"Show"];
        UNNotificationAction *show=[UNNotificationAction actionWithIdentifier:@"show" title:title options:4];
        [title appendString:@" edited"];
        NSMutableArray *actions=[NSMutableArray arrayWithObject:show];
        NSMutableString *intent=[NSMutableString stringWithString:@"test.example"];
        UNNotificationCategory *category=[UNNotificationCategory categoryWithIdentifier:@"terminal.finished"
            actions:actions intentIdentifiers:@[intent] options:1];
        [actions removeAllObjects]; [intent appendString:@".changed"];
        if (!category || ![show.title isEqualToString:@"Show"] || category.actions.count!=1 ||
            ![category.intentIdentifiers[0] isEqualToString:@"test.example"] || category.options!=1 ||
            [UNNotificationAction actionWithIdentifier:@"" title:@"Bad" options:0]) return 2;
        UNUserNotificationCenter *center=[UNUserNotificationCenter currentNotificationCenter];
        dispatch_semaphore_t wait=dispatch_semaphore_create(0);
        [center setNotificationCategories:[NSSet setWithObject:category]];
        __block BOOL correct=NO;
        [center getNotificationCategoriesWithCompletionHandler:^(NSSet *result){
            correct=result.count==1 && [result anyObject]==category;
            dispatch_semaphore_signal(wait);
        }];
        if(dispatch_semaphore_wait(wait,dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC)) || !correct) return 3;
        dispatch_queue_t main=dispatch_get_main_queue();
        [center requestAuthorizationWithOptions:1 completionHandler:^(BOOL granted,NSError *error){
            (void)error;
            if(granted) _exit(4);
            dispatch_async(main,^{
                puts("PD_USER_NOTIFICATIONS_ACTIONS_PASS registered immutable categories, no authorization granted");
                fflush(stdout);
                _exit(0);
            });
        }];
        dispatch_main();
    }
}
