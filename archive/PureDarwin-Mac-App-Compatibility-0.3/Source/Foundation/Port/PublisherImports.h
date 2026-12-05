#ifndef PD_FOUNDATION_PUBLISHER_IMPORTS_H
#define PD_FOUNDATION_PUBLISHER_IMPORTS_H
@class NSNotificationCenter, NSTimer, NSRunLoop;
@interface NSNotificationCenter : NSObject
@end
@interface NSTimer : NSObject
@end
@interface NSRunLoop : NSObject
@end
typedef NSString *NSRunLoopMode __attribute__((swift_wrapper(struct)));

void * _Nonnull pd_pub_lock_create(void);
void pd_pub_lock_destroy(void * _Nonnull lock);
void pd_pub_lock_enter(void * _Nonnull lock);
void pd_pub_lock_leave(void * _Nonnull lock);

NSObject * _Nonnull pd_pub_notification_observe(NSNotificationCenter * _Nonnull center,
    NSNotificationName _Nonnull name, id _Nullable sender,
    void (^ _Nonnull callback)(NSNotification * _Nonnull));
void pd_pub_notification_remove(NSNotificationCenter * _Nonnull center, NSObject * _Nonnull observer);
NSNotificationCenter * _Nonnull pd_pub_notification_default(void);
NSNotificationName _Nonnull pd_pub_notification_name(const char * _Nonnull name);
int pd_pub_notification_equal(NSNotificationName _Nonnull left, NSNotificationName _Nonnull right);
void pd_pub_notification_post(NSNotificationCenter * _Nonnull center, NSNotificationName _Nonnull name,
    id _Nullable sender);

NSRunLoop * _Nonnull pd_pub_current_runloop(void);
NSRunLoopMode _Nonnull pd_pub_runloop_default_mode(void);
NSRunLoopMode _Nonnull pd_pub_runloop_common_modes(void);
void pd_pub_runloop_pump(double duration);
void * _Nullable pd_pub_timer_start(NSRunLoop * _Nonnull runLoop, NSRunLoopMode _Nonnull mode,
    double interval, double tolerance, void (^ _Nonnull callback)(void));
void pd_pub_timer_cancel(void * _Nonnull handle);
#endif
