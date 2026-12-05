#import <Foundation/NSCharacterSet.h>
#import <Foundation/NSURL.h>
#include <stdint.h>

NSURL * _Nullable pd_url_components_parse(const uint8_t * _Nullable bytes, size_t count);
NSURL * _Nonnull pd_file_url_with_directory(const uint8_t * _Nullable bytes, size_t count, int directory);
NSURL * _Nonnull pd_url_append_component(NSURL * _Nonnull url, const uint8_t * _Nullable bytes, size_t count, int directory);

NSCharacterSet * _Nonnull pd_charset_from_utf8(const uint8_t * _Nullable bytes, size_t count);
NSCharacterSet * _Nonnull pd_charset_builtin(int kind);
NSCharacterSet * _Nonnull pd_charset_union(NSCharacterSet * _Nonnull first, NSCharacterSet * _Nonnull second);
NSCharacterSet * _Nonnull pd_charset_remove(NSCharacterSet * _Nonnull set, const uint8_t * _Nullable bytes, size_t count);
int pd_charset_scalar(NSCharacterSet * _Nonnull set, uint32_t scalar);
