#include <stddef.h>
void * _Nullable pd_observation_mutex_create(void);
void pd_observation_mutex_destroy(void * _Nonnull lock);
void pd_observation_mutex_lock(void * _Nonnull lock);
void pd_observation_mutex_unlock(void * _Nonnull lock);
