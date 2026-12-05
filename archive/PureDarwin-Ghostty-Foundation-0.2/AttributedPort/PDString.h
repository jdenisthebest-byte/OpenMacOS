#import <Foundation/NSString.h>
#import <Foundation/NSData.h>
NSString * _Nullable pd_string_decode_data(NSData * _Nonnull data,NSUInteger encoding);
NSString * _Nullable pd_string_decode_cstring(const char * _Nonnull bytes,NSUInteger encoding);
NSString * _Nonnull pd_string_vformat(NSString * _Nonnull format,va_list args);
NSString * _Nonnull pd_string_from_utf16(const unichar * _Nullable bytes, NSUInteger length);
NSUInteger pd_string_length(NSString * _Nonnull s);
void pd_string_get_utf16(NSString * _Nonnull s,unichar * _Nonnull value);
NSString * _Nonnull pd_string_capitalized(NSString * _Nonnull s);
NSUInteger pd_string_byte_count(NSString * _Nonnull s,NSUInteger encoding);
NSString * _Nonnull pd_string_replace(NSString * _Nonnull s,NSString * _Nonnull a,NSString * _Nonnull b,
                                     NSUInteger options,NSUInteger start,NSUInteger length);
NSComparisonResult pd_string_case_compare(NSString * _Nonnull a,NSString * _Nonnull b,int localized);
NSData * _Nullable pd_string_encode_data(NSString * _Nonnull value,NSUInteger encoding);
