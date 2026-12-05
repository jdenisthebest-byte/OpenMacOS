#import <Foundation/NSObject.h>

@class NSString;
@class NSMenuItem;

@interface NSMenu : NSObject
- (instancetype)initWithTitle:(NSString *)title;
- (void)addItem:(NSMenuItem *)item;
- (int)indexOfItem:(NSMenuItem *)item;
- (void)itemChanged:(NSMenuItem *)item;
@end

@interface NSMenuItem : NSObject
- (instancetype)initWithTitle:(NSString *)title action:(SEL)action keyEquivalent:(NSString *)keyEquivalent;
- (void)setTitle:(NSString *)title;
@end

@interface NSViewController : NSObject
- (NSString *)identifier;
- (void)setIdentifier:(NSString *)identifier;
@end
