#import <Foundation/NSLocale.h>
#include <stdint.h>
#include <stddef.h>
NSLocale * _Nonnull pd_make_locale(const char * _Nonnull identifier);
const char * _Nonnull pd_locale_id(void);
int32_t pd_unit_format(const char * _Nonnull locale, const uint16_t * _Nonnull skeleton, int32_t length,
                       double value, uint16_t * _Nonnull buffer, int32_t capacity);
int32_t pd_list_format(const char * _Nonnull locale, int32_t width, const uint16_t * _Nonnull flat,
                       const int32_t * _Nonnull lengths, int32_t count, uint16_t * _Nonnull buffer, int32_t capacity);
void pd_random_bytes(void * _Nonnull bytes, size_t size);
int32_t pd_date_format(const char * _Nonnull locale,int32_t dateStyle,int32_t timeStyle,double unixTime,
                       uint16_t * _Nonnull buffer,int32_t capacity);
