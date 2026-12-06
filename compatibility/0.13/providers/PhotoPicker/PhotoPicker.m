#import "PhotoPicker.h"
#import <CoreGraphics/CGGeometry.h>
#import <Foundation/NSString.h>

@interface NSView : NSObject
- (instancetype)initWithFrame:(CGRect)frame;
- (void)addSubview:(NSView *)view;
@end
@interface NSTextField : NSView
- (void)setStringValue:(NSString *)text;
- (void)setEditable:(BOOL)editable;
- (void)setBezeled:(BOOL)bezeled;
- (void)setDrawsBackground:(BOOL)drawsBackground;
@end
@interface NSButton : NSView
- (void)setTitle:(NSString *)title;
- (void)setTarget:(id)target;
- (void)setAction:(SEL)action;
@end

@implementation PHPickerViewController
- (instancetype)initWithOpenMacPicker:(BOOL)empty
{
    (void)empty;
    return [super initWithNibName:nil bundle:nil];
}
- (void)loadView
{
    NSView *view = [[NSView alloc] initWithFrame:CGRectMake(0, 0, 360, 132)];
    NSTextField *status = [[NSTextField alloc] initWithFrame:CGRectMake(20, 74, 320, 28)];
    [status setEditable:NO];
    [status setBezeled:NO];
    [status setDrawsBackground:NO];
    [status setStringValue:@"No photo library is available."];
    [view addSubview:status];
    [status release];
    NSButton *cancel = [[NSButton alloc] initWithFrame:CGRectMake(240, 20, 100, 32)];
    [cancel setTitle:@"Cancel"];
    [cancel setTarget:self];
    [cancel setAction:@selector(cancelSelection:)];
    [view addSubview:cancel];
    [cancel release];
    [self setView:view];
    [view release];
}
- (void)cancelSelection:(id)sender
{
    if (_openMacCancel) _openMacCancel();
    else [self dismissController:sender];
}
- (void)dealloc
{
    [_openMacCancel release];
    [_openMacState release];
    [super dealloc];
}
@end
