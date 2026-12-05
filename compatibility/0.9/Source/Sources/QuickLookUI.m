#import <AppKit/AppKit.h>

@interface NSObject (PDPreviewItem)
- (NSURL *)previewItemURL;
- (NSString *)previewItemTitle;
@end

@interface QLPreviewView : NSView
@property (nonatomic, retain) id previewItem;
@property (nonatomic) BOOL shouldCloseWithWindow;
- (instancetype)initWithFrame:(NSRect)frame style:(NSInteger)style;
- (void)refreshPreviewItem;
- (void)close;
@end

@implementation QLPreviewView {
    NSView *_preview;
}
- (instancetype)initWithFrame:(NSRect)frame style:(NSInteger)style { return [super initWithFrame:frame]; }
- (void)setPreviewItem:(id)item {
    if (item != _previewItem) {
        [_previewItem release];
        _previewItem = [item retain];
    }
    [self refreshPreviewItem];
}
- (void)clearPreview {
    [_preview removeFromSuperview];
    [_preview release];
    _preview = nil;
}
- (void)refreshPreviewItem {
    [self clearPreview];
    NSURL *URL = [_previewItem isKindOfClass:[NSURL class]] ? _previewItem :
        [_previewItem respondsToSelector:@selector(previewItemURL)] ? [_previewItem previewItemURL] : nil;
    if (![URL isFileURL]) return;

    NSString *path = [URL path];
    NSFileManager *manager = [NSFileManager defaultManager];
    NSDictionary *attributes = [manager attributesOfItemAtPath:path error:NULL];
    NSString *text = nil;
    NSImage *image = nil;
    if ([[attributes objectForKey:NSFileType] isEqual:NSFileTypeRegular] &&
        [[attributes objectForKey:NSFileSize] unsignedLongLongValue] <= 8 * 1024 * 1024) {
        image = [[[NSImage alloc] initWithContentsOfFile:path] autorelease];
        if (!image) text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    }
    if (image) {
        NSImageView *view = [[NSImageView alloc] initWithFrame:[self bounds]];
        [view setImageScaling:NSImageScaleProportionallyUpOrDown];
        [view setImage:image];
        _preview = view;
    } else {
        NSTextView *document = [[NSTextView alloc] initWithFrame:[self bounds]];
        [document setEditable:NO];
        [document setString:text ?: @"A preview is unavailable for this file."];
        [document setAutoresizingMask:NSViewWidthSizable];
        NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:[self bounds]];
        [scroll setHasVerticalScroller:YES];
        [scroll setDocumentView:document];
        [document release];
        _preview = scroll;
    }
    [_preview setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    [self addSubview:_preview];
}
- (void)close { self.previewItem = nil; }
- (void)dealloc {
    [self clearPreview];
    [_previewItem release];
    [super dealloc];
}
@end

@class QLPreviewPanel;
@protocol PDPreviewPanelDataSource <NSObject>
- (NSInteger)numberOfPreviewItemsInPreviewPanel:(QLPreviewPanel *)panel;
- (id)previewPanel:(QLPreviewPanel *)panel previewItemAtIndex:(NSInteger)index;
@end
@interface QLPreviewPanel : NSPanel
@property (nonatomic, assign) id<PDPreviewPanelDataSource> dataSource;
@property (nonatomic) NSInteger currentPreviewItemIndex;
+ (instancetype)sharedPreviewPanel;
+ (BOOL)sharedPreviewPanelExists;
- (void)reloadData;
- (void)refreshCurrentPreviewItem;
- (id)currentPreviewItem;
@end
@implementation QLPreviewPanel
static QLPreviewPanel *SharedPreview;
+ (instancetype)sharedPreviewPanel {
    if (!SharedPreview) {
        NSRect frame = NSMakeRect(0, 0, 640, 460);
        SharedPreview = [[self alloc] initWithContentRect:frame
            styleMask:NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask | NSUtilityWindowMask
            backing:NSBackingStoreBuffered defer:NO];
        [SharedPreview setReleasedWhenClosed:NO];
        [SharedPreview setContentView:[[[QLPreviewView alloc] initWithFrame:frame style:0] autorelease]];
        [SharedPreview setTitle:@"Quick Look"];
        [SharedPreview center];
    }
    return SharedPreview;
}
+ (BOOL)sharedPreviewPanelExists { return SharedPreview != nil; }
- (void)setCurrentPreviewItemIndex:(NSInteger)index {
    _currentPreviewItemIndex = index;
    [self refreshCurrentPreviewItem];
}
- (id)currentPreviewItem {
    NSInteger count = [self.dataSource numberOfPreviewItemsInPreviewPanel:self];
    if (self.currentPreviewItemIndex < 0 || self.currentPreviewItemIndex >= count) return nil;
    return [self.dataSource previewPanel:self previewItemAtIndex:self.currentPreviewItemIndex];
}
- (void)reloadData { [self refreshCurrentPreviewItem]; }
- (void)refreshCurrentPreviewItem {
    [(QLPreviewView *)[self contentView] setPreviewItem:[self currentPreviewItem]];
}
- (void)orderFront:(id)sender {
    [self reloadData];
    [super orderFront:sender];
}
@end
