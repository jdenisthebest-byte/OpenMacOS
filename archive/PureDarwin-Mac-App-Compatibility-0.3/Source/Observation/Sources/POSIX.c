#include "POSIX.h"
#include <stdlib.h>
#include <pthread.h>
static pthread_once_t once=PTHREAD_ONCE_INIT;
static pthread_key_t key;
static void makeKey(void) { if (pthread_key_create(&key,NULL)) abort(); }
void *_swift_observation_tls_get(void) {
    if (pthread_once(&once,makeKey)) abort();
    return pthread_getspecific(key);
}
void _swift_observation_tls_set(void *value) {
    if (pthread_once(&once,makeKey) || pthread_setspecific(key,value)) abort();
}
void *pd_observation_mutex_create(void) {
    pthread_mutex_t *p=malloc(sizeof(*p));
    if (p && pthread_mutex_init(p,NULL)) { free(p); return NULL; }
    return p;
}
void pd_observation_mutex_destroy(void *p) {
    if (pthread_mutex_destroy(p)) abort();
    free(p);
}
void pd_observation_mutex_lock(void *p) { if (pthread_mutex_lock(p)) abort(); }
void pd_observation_mutex_unlock(void *p) { if (pthread_mutex_unlock(p)) abort(); }
