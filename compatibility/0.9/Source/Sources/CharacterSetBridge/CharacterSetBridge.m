#import "CharacterSetBridge.h"
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <Foundation/NSURLComponents.h>

static NSString *Text(const uint8_t *bytes, size_t size) {
    return [[[NSString alloc] initWithBytes:bytes length:size encoding:NSUTF8StringEncoding] autorelease];
}
NSCharacterSet *pd_charset_from_utf8(const uint8_t *bytes, size_t count) {
    return [NSCharacterSet characterSetWithCharactersInString:Text(bytes, count) ?: @""];
}
NSCharacterSet *pd_charset_builtin(int kind) {
    switch (kind) {
    case 0: return [NSCharacterSet URLQueryAllowedCharacterSet];
    case 1: return [NSCharacterSet URLPathAllowedCharacterSet];
    case 2: return [NSCharacterSet URLHostAllowedCharacterSet];
    case 3: return [NSCharacterSet controlCharacterSet];
    default: return (NSCharacterSet *)CFCharacterSetGetPredefined(kCFCharacterSetIllegal);
    }
}
NSCharacterSet *pd_charset_union(NSCharacterSet *first, NSCharacterSet *second) {
    CFMutableCharacterSetRef result = CFCharacterSetCreateMutableCopy(NULL, (CFCharacterSetRef)first);
    CFCharacterSetUnion(result, (CFCharacterSetRef)second);
    NSCharacterSet *immutable = (NSCharacterSet *)CFCharacterSetCreateCopy(NULL, result);
    CFRelease(result);
    return [immutable autorelease];
}
NSCharacterSet *pd_charset_remove(NSCharacterSet *set, const uint8_t *bytes, size_t count) {
    NSMutableCharacterSet *result = [[set mutableCopy] autorelease];
    [result removeCharactersInString:Text(bytes, count) ?: @""];
    return [[result copy] autorelease];
}
int pd_charset_scalar(NSCharacterSet *set, uint32_t scalar) { return [set longCharacterIsMember:scalar]; }

NSURL *pd_url_components_parse(const uint8_t *bytes, size_t count) {
    NSString *text = Text(bytes, count);
    return text ? [[NSURLComponents componentsWithString:text] URL] : nil;
}

NSURL *pd_file_url_with_directory(const uint8_t *bytes, size_t count, int directory) {
    return [NSURL fileURLWithPath:Text(bytes, count) isDirectory:directory != 0];
}

NSURL *pd_url_append_component(NSURL *url, const uint8_t *bytes, size_t count, int directory) {
    return [url URLByAppendingPathComponent:Text(bytes, count) isDirectory:directory != 0] ?: url;
}
