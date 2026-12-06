#import <AppKit/NSAlert.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSString.h>
#import <Security/SecCertificate.h>
#import <dispatch/dispatch.h>

@interface SFCertificatePanel : NSObject
@end
@implementation SFCertificatePanel {
    NSString *_title;
    NSString *_button;
}
+ (instancetype)sharedCertificatePanel
{
    static SFCertificatePanel *panel;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ panel = [[self alloc] init]; });
    return panel;
}
- (void)setTitle:(NSString *)title
{
    NSString *copy = [title copy];
    [_title release];
    _title = copy;
}
- (void)setDefaultButtonTitle:(NSString *)title
{
    NSString *copy = [title copy];
    [_button release];
    _button = copy;
}
- (NSAlert *)alertForCertificates:(NSArray *)certificates
{
    NSMutableArray *subjects = [NSMutableArray array];
    for (id item in certificates) {
        if (CFGetTypeID((CFTypeRef)item) != SecCertificateGetTypeID()) continue;
        CFStringRef description = SecCertificateCopySubjectSummary((SecCertificateRef)item);
        if (description) {
            [subjects addObject:(NSString *)description];
            CFRelease(description);
        }
    }
    NSAlert *alert = [[[NSAlert alloc] init] autorelease];
    [alert setMessageText:_title ?: @"Certificates"];
    [alert setInformativeText:[subjects componentsJoinedByString:@"\n"]];
    [alert addButtonWithTitle:_button ?: @"Close"];
    return alert;
}
- (NSInteger)runModalForCertificates:(NSArray *)certificates showGroup:(BOOL)showGroup
{
    (void)showGroup;
    return [[self alertForCertificates:certificates] runModal];
}
- (void)beginSheetForWindow:(NSWindow *)window modalDelegate:(id)delegate
            didEndSelector:(SEL)selector contextInfo:(void *)context
              certificates:(NSArray *)certificates showGroup:(BOOL)showGroup
{
    (void)showGroup;
    [[self alertForCertificates:certificates] beginSheetModalForWindow:window modalDelegate:delegate
        didEndSelector:selector contextInfo:context];
}
- (void)dealloc
{
    [_title release];
    [_button release];
    [super dealloc];
}
@end
