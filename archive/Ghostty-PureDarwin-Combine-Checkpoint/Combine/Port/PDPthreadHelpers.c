/* SPDX-License-Identifier: MIT */
#include "COpenCombineHelpers.h"
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdlib.h>

/* PureDarwin exports the POSIX symbol without the legacy Darwin header suffix. */
#if defined(__APPLE__)
extern int pd_pthread_mutexattr_destroy(pthread_mutexattr_t *) __asm__("_pthread_mutexattr_destroy");
#else
#define pd_pthread_mutexattr_destroy pthread_mutexattr_destroy
#endif

struct pd_mutex {
    pthread_mutex_t m;
    _Atomic uintptr_t owner;
};
static _Atomic uint64_t identifier;
static void check(int status) { if (status) abort(); }

uint64_t opencombine_next_combine_identifier(void) {
    return atomic_fetch_add_explicit(&identifier, 1, memory_order_relaxed);
}
static struct pd_mutex *new_mutex(bool recursive) {
    struct pd_mutex *p = malloc(sizeof(*p));
    if (!p) abort();
    atomic_init(&p->owner, 0);
    pthread_mutexattr_t a;
    check(pthread_mutexattr_init(&a));
    check(pthread_mutexattr_settype(&a, recursive ? PTHREAD_MUTEX_RECURSIVE : PTHREAD_MUTEX_ERRORCHECK));
    check(pthread_mutex_init(&p->m, &a));
    check(pd_pthread_mutexattr_destroy(&a));
    return p;
}
static void drop_mutex(void *value) {
    struct pd_mutex *p = value;
    check(pthread_mutex_destroy(&p->m));
    free(p);
}

OpenCombineUnfairLock opencombine_unfair_lock_alloc(void) {
    return (OpenCombineUnfairLock){new_mutex(false)};
}
void opencombine_unfair_lock_lock(OpenCombineUnfairLock m) {
    struct pd_mutex *p = m.opaque;
    check(pthread_mutex_lock(&p->m));
    atomic_store_explicit(&p->owner, (uintptr_t)pthread_self(), memory_order_relaxed);
}
void opencombine_unfair_lock_assert_owner(OpenCombineUnfairLock m) {
    struct pd_mutex *p = m.opaque;
    if (atomic_load_explicit(&p->owner, memory_order_relaxed) != (uintptr_t)pthread_self()) abort();
}
void opencombine_unfair_lock_unlock(OpenCombineUnfairLock m) {
    struct pd_mutex *p = m.opaque;
    opencombine_unfair_lock_assert_owner(m);
    atomic_store_explicit(&p->owner, 0, memory_order_relaxed);
    check(pthread_mutex_unlock(&p->m));
}
void opencombine_unfair_lock_dealloc(OpenCombineUnfairLock m) { drop_mutex(m.opaque); }

OpenCombineUnfairRecursiveLock opencombine_unfair_recursive_lock_alloc(void) {
    return (OpenCombineUnfairRecursiveLock){new_mutex(true)};
}
void opencombine_unfair_recursive_lock_lock(OpenCombineUnfairRecursiveLock m) {
    check(pthread_mutex_lock(&((struct pd_mutex *)m.opaque)->m));
}
void opencombine_unfair_recursive_lock_unlock(OpenCombineUnfairRecursiveLock m) {
    check(pthread_mutex_unlock(&((struct pd_mutex *)m.opaque)->m));
}
void opencombine_unfair_recursive_lock_dealloc(OpenCombineUnfairRecursiveLock m) { drop_mutex(m.opaque); }

void opencombine_stop_in_debugger(void) { raise(SIGTRAP); }
