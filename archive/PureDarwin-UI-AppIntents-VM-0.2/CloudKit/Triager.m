#include "CloudKit.h"

extern long write(int, const void *, unsigned long);
extern void *dispatch_semaphore_create(long count);
extern long dispatch_semaphore_signal(void *sema);
extern long dispatch_semaphore_wait(void *sema, unsigned long long deadline);
extern unsigned long long dispatch_time(unsigned long long base, long long nanos);
#define TRACE(s) ((void)write(2, "CK TRIAGE: " s "\n", sizeof("CK TRIAGE: " s "\n") - 1))
int main(int argc, char **argv) {
    TRACE("entered main; CloudKit linked");
    if (argc != 2) return 0;
    if (argv[1][0] == 'c') {
        TRACE("send NSObject class message");
        if (![NSObject class]) return 2;
        TRACE("send NSString isEqualToString");
        if (![@"probe" isEqualToString:@"probe"]) return 3;
        TRACE("send CKErrorDomain string message");
        if (![CKErrorDomain isEqualToString:@"CKErrorDomain"]) return 4;
        TRACE("allocate CKRecordZoneID");
        if (![[CKRecordZoneID alloc] initWithZoneName:@"test" ownerName:@"local"]) return 5;
    } else if (argv[1][0] == 'd') {
        TRACE("create semaphore");
        void *sema = dispatch_semaphore_create(0);
        if (!sema) return 6;
        TRACE("capture sema in asynchronous block");
        dispatch_async(dispatch_get_global_queue(0, 0), ^{
            TRACE("dispatch invoked block");
            dispatch_semaphore_signal(sema);
        });
        TRACE("wait on semaphore");
        if (dispatch_semaphore_wait(sema, dispatch_time(0, 2000000000LL))) return 7;
    }
    TRACE("PASS");
    return 0;
}
