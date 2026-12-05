#import "PDString.h"
NSString *pd_string_decode_data(NSData *data,NSUInteger enc) {
    return [[[NSString alloc] initWithData:data encoding:enc] autorelease];
}
NSString *pd_string_decode_cstring(const char *bytes,NSUInteger enc) {
    return [[[NSString alloc] initWithCString:bytes encoding:enc] autorelease];
}
NSString *pd_string_vformat(NSString *s,va_list args) {
    return [[[NSString alloc] initWithFormat:s arguments:args] autorelease] ?: @"";
}
NSString *pd_string_from_utf16(const unichar *bytes,NSUInteger n) {
    return n ? [NSString stringWithCharacters:bytes length:n] : @"";
}
NSUInteger pd_string_length(NSString *s) { return [s length]; }
void pd_string_get_utf16(NSString *s,unichar *out) { [s getCharacters:out]; }
NSString *pd_string_capitalized(NSString *s) { return [s capitalizedString]; }
NSUInteger pd_string_byte_count(NSString *s,NSUInteger enc) { return [s lengthOfBytesUsingEncoding:enc]; }
NSString *pd_string_replace(NSString *s,NSString *a,NSString *b,NSUInteger options,NSUInteger start,NSUInteger length) {
    if ([a length] == 0) return s;
    return [s stringByReplacingOccurrencesOfString:a withString:b options:options range:NSMakeRange(start,length)];
}
NSComparisonResult pd_string_case_compare(NSString *a,NSString *b,int localized) {
    return localized ? [a localizedCaseInsensitiveCompare:b] : [a caseInsensitiveCompare:b];
}
NSData *pd_string_encode_data(NSString *value,NSUInteger encoding) { return [value dataUsingEncoding:encoding]; }
