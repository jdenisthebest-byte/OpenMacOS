#import <Foundation/NSObject.h>

@interface NSItemProvider : NSObject
@end

@class NSView, NSString, NSBundle;
@interface NSViewController : NSObject
- (instancetype)initWithNibName:(NSString *)name bundle:(NSBundle *)bundle;
- (void)setView:(NSView *)view;
- (void)dismissController:(id)sender;
@end

@interface PHPickerViewController : NSViewController
- (instancetype)initWithOpenMacPicker:(BOOL)empty __attribute__((swift_name("init(openMacPicker:)")));
@property(nonatomic, retain) NSObject *openMacState;
@property(nonatomic, copy) void (^openMacCancel)(void);
@end
