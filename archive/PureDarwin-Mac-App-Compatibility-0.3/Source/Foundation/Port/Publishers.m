/* SPDX-License-Identifier: MPL-2.0 */
#import <Foundation/NSNotification.h>
#import <Foundation/NSString.h>
#import <Foundation/NSRunLoop.h>
#include <CoreFoundation/CoreFoundation.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
/* Stock PureDarwin exports the unsuffixed pthread cleanup entry. */
extern int pd_pub_mutexattr_destroy(pthread_mutexattr_t *) __asm__("_pthread_mutexattr_destroy");

void *pd_pub_lock_create(void) {
    pthread_mutex_t *lock = malloc(sizeof(*lock));
    pthread_mutexattr_t attributes;
    if (!lock || pthread_mutexattr_init(&attributes) ||
        pthread_mutexattr_settype(&attributes, PTHREAD_MUTEX_RECURSIVE) ||
        pthread_mutex_init(lock, &attributes)) abort();
    pd_pub_mutexattr_destroy(&attributes);
    return lock;
}
void pd_pub_lock_destroy(void *lock) {
    pthread_mutex_destroy(lock);
    free(lock);
}
void pd_pub_lock_enter(void *lock) { pthread_mutex_lock(lock); }
void pd_pub_lock_leave(void *lock) { pthread_mutex_unlock(lock); }

NSObject *pd_pub_notification_observe(NSNotificationCenter *center, NSNotificationName name,
    id sender, void (^callback)(NSNotification *)) {
    return [center addObserverForName:name object:sender queue:nil usingBlock:callback];
}
void pd_pub_notification_remove(NSNotificationCenter *center, NSObject *observer) {
    [center removeObserver:observer];
}
NSNotificationCenter *pd_pub_notification_default(void) { return [NSNotificationCenter defaultCenter]; }
NSNotificationName pd_pub_notification_name(const char *name) { return [NSString stringWithUTF8String:name]; }
int pd_pub_notification_equal(NSNotificationName left, NSNotificationName right) { return [left isEqualToString:right] ? 1 : 0; }
void pd_pub_notification_post(NSNotificationCenter *center, NSNotificationName name, id sender) {
    [center postNotificationName:name object:sender];
}
NSRunLoop *pd_pub_current_runloop(void) { return [NSRunLoop currentRunLoop]; }
NSRunLoopMode pd_pub_runloop_default_mode(void) { return NSDefaultRunLoopMode; }
NSRunLoopMode pd_pub_runloop_common_modes(void) { return NSRunLoopCommonModes; }
void pd_pub_runloop_pump(double duration) { (void)CFRunLoopRunInMode(kCFRunLoopDefaultMode, duration, 0); }

/* Use CFRunLoop rather than NSTimer's dispatch-backed scheduling: the passed
 * run-loop and mode actually decide where callbacks are delivered. */
void *pd_pub_timer_start(NSRunLoop *runLoop, NSRunLoopMode mode, double interval,
                         double tolerance, void (^callback)(void)) {
    CFRunLoopRef loop = [runLoop getCFRunLoop];
    if (!loop) return NULL;
    CFStringRef loopMode;
    int releaseMode = 0;
    if ([mode isEqualToString:NSDefaultRunLoopMode]) loopMode = kCFRunLoopDefaultMode;
    else if ([mode isEqualToString:NSRunLoopCommonModes]) loopMode = kCFRunLoopCommonModes;
    else {
        loopMode = CFStringCreateWithCString(NULL, [mode UTF8String], kCFStringEncodingUTF8);
        if (!loopMode) return NULL;
        releaseMode = 1;
    }
    CFRunLoopTimerRef timer = CFRunLoopTimerCreateWithHandler(NULL,
        CFAbsoluteTimeGetCurrent() + interval, interval, 0, 0, ^(CFRunLoopTimerRef unused) {
            (void)unused;
            callback();
        });
    if (timer) {
        CFRunLoopTimerSetTolerance(timer, tolerance);
        CFRunLoopAddTimer(loop, timer, loopMode);
        CFRunLoopWakeUp(loop);
    }
    if (releaseMode) CFRelease(loopMode);
    return timer;
}
void pd_pub_timer_cancel(void *handle) {
    CFRunLoopTimerInvalidate(handle);
    CFRelease(handle);
}
