#import <AppKit/AppKit.h>
#import <objc/runtime.h>

@interface NSLayoutGuide : NSObject
- (instancetype)initWithOwningView:(NSView *)view;
@property (readonly, assign) NSView *owningView;
@property (readonly) NSRect layoutFrame;
@end

@implementation NSLayoutGuide {
    NSView *_owningView;
}
- (instancetype)initWithOwningView:(NSView *)view {
    if ((self = [super init])) objc_storeWeak((id *)&_owningView, view);
    return self;
}
- (NSView *)owningView { return objc_loadWeak((id *)&_owningView); }
- (NSRect)layoutFrame { return [self.owningView bounds]; }
- (NSLayoutXAxisAnchor *)leftAnchor { return [self.owningView leftAnchor]; }
- (NSLayoutXAxisAnchor *)rightAnchor { return [self.owningView rightAnchor]; }
- (NSLayoutXAxisAnchor *)leadingAnchor { return [self.owningView leadingAnchor]; }
- (NSLayoutXAxisAnchor *)trailingAnchor { return [self.owningView trailingAnchor]; }
- (NSLayoutXAxisAnchor *)centerXAnchor { return [self.owningView centerXAnchor]; }
- (NSLayoutYAxisAnchor *)topAnchor { return [self.owningView topAnchor]; }
- (NSLayoutYAxisAnchor *)bottomAnchor { return [self.owningView bottomAnchor]; }
- (NSLayoutYAxisAnchor *)centerYAnchor { return [self.owningView centerYAnchor]; }
- (NSLayoutDimension *)widthAnchor { return [self.owningView widthAnchor]; }
- (NSLayoutDimension *)heightAnchor { return [self.owningView heightAnchor]; }
- (void)dealloc { objc_storeWeak((id *)&_owningView, nil); [super dealloc]; }
@end

@implementation NSView (PDLayoutMetrics)
static char compressionAxes[2];
static char safeAreaGuideKey;

- (NSLayoutPriority)contentCompressionResistancePriorityForOrientation:(NSLayoutConstraintOrientation)axis {
    if (axis != NSLayoutConstraintOrientationHorizontal && axis != NSLayoutConstraintOrientationVertical) return 750;
    NSNumber *value = objc_getAssociatedObject(self, &compressionAxes[axis]);
    return value ? [value floatValue] : 750;
}
- (void)setContentCompressionResistancePriority:(NSLayoutPriority)value forOrientation:(NSLayoutConstraintOrientation)axis {
    if (axis != NSLayoutConstraintOrientationHorizontal && axis != NSLayoutConstraintOrientationVertical) return;
    objc_setAssociatedObject(self, &compressionAxes[axis], [NSNumber numberWithFloat:value], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [[self superview] setNeedsLayout:YES];
}
- (NSLayoutGuide *)safeAreaLayoutGuide {
    NSLayoutGuide *guide = objc_getAssociatedObject(self, &safeAreaGuideKey);
    if (!guide) {
        guide = [[[NSLayoutGuide alloc] initWithOwningView:self] autorelease];
        objc_setAssociatedObject(self, &safeAreaGuideKey, guide, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return guide;
}
@end

@implementation NSTextField (PDLineBreaking)
- (NSLineBreakMode)lineBreakMode { return [[self cell] lineBreakMode]; }
- (void)setLineBreakMode:(NSLineBreakMode)mode {
    [[self cell] setLineBreakMode:mode];
    [self setNeedsDisplay:YES];
}
@end

NSString * const NSFontFeatureSettingsAttribute = @"NSFontFeatureSettingsAttribute";
NSString * const NSFontFeatureTypeIdentifierKey = @"NSFontFeatureTypeIdentifierKey";
NSString * const NSFontFeatureSelectorIdentifierKey = @"NSFontFeatureSelectorIdentifierKey";
NSString * const NSFontDescriptorSystemDesignRounded = @"NSCTFontUIFontDesignRounded";
NSString * const NSNotApplicablePlaceholderBindingOption = @"NSNotApplicablePlaceholder";
NSString * const NSWorkspaceDidWakeNotification = @"NSWorkspaceDidWakeNotification";

@interface NSTableRowView : NSView
@property (nonatomic, getter=isSelected) BOOL selected;
@property (nonatomic, getter=isEmphasized) BOOL emphasized;
@property (nonatomic, getter=isGroupRowStyle) BOOL groupRowStyle;
@property (nonatomic, retain) NSColor *backgroundColor;
@property (nonatomic) NSInteger selectionHighlightStyle;
- (void)drawBackgroundInRect:(NSRect)rect;
- (void)drawSelectionInRect:(NSRect)rect;
@end

@implementation NSTableRowView
- (void)setSelected:(BOOL)value { _selected = value; [self setNeedsDisplay:YES]; }
- (void)setEmphasized:(BOOL)value { _emphasized = value; [self setNeedsDisplay:YES]; }
- (void)setBackgroundColor:(NSColor *)color {
    if (_backgroundColor != color) {
        [_backgroundColor release];
        _backgroundColor = [color retain];
    }
    [self setNeedsDisplay:YES];
}
- (void)drawBackgroundInRect:(NSRect)rect {
    if (self.backgroundColor) {
        [self.backgroundColor setFill];
        NSRectFill(rect);
    }
}
- (void)drawSelectionInRect:(NSRect)rect {
    if (!self.selected || self.selectionHighlightStyle == -1) return;
    NSColor *fill = self.emphasized ? [NSColor selectedControlColor] : [NSColor secondarySelectedControlColor];
    [fill setFill];
    NSRectFill(rect);
}
- (void)drawRect:(NSRect)dirtyRect {
    NSRect rect = NSIntersectionRect(dirtyRect, [self bounds]);
    [self drawBackgroundInRect:rect];
    [self drawSelectionInRect:rect];
}
- (void)dealloc {
    [_backgroundColor release];
    [super dealloc];
}
@end

@class NSGridView;

@interface NSGridCell : NSObject
@property (retain) NSView *contentView;
@end
@implementation NSGridCell
- (void)dealloc { [_contentView release]; [super dealloc]; }
@end

@interface NSGridRow : NSObject
@property (nonatomic, getter=isHidden) BOOL hidden;
@property (assign) NSGridView *owner;
@property (retain) NSMutableArray *cells;
@end

@interface NSGridView : NSView
@property (nonatomic) CGFloat rowSpacing;
@property (nonatomic) CGFloat columnSpacing;
@property (nonatomic) NSInteger rowAlignment;
@property (readonly) NSInteger numberOfRows;
@property (readonly) NSInteger numberOfColumns;
+ (instancetype)gridViewWithViews:(NSArray *)views;
- (NSGridRow *)rowAtIndex:(NSInteger)index;
- (NSGridCell *)cellAtColumnIndex:(NSInteger)column rowIndex:(NSInteger)row;
- (void)moveColumnAtIndex:(NSInteger)from toIndex:(NSInteger)to;
- (void)gridChanged;
@end

@implementation NSGridRow
- (void)setHidden:(BOOL)hidden {
    if (_hidden == hidden) return;
    _hidden = hidden;
    for (NSGridCell *cell in self.cells) [[cell contentView] setHidden:hidden];
    [self.owner gridChanged];
}
- (void)dealloc { [_cells release]; [super dealloc]; }
@end

@interface NSView (PDGridSizing)
- (NSSize)intrinsicContentSize;
@end

static NSSize GridDesiredSize(NSView *view) {
    if (!view) return NSMakeSize(0, 0);
    NSSize size = [view respondsToSelector:@selector(intrinsicContentSize)] ?
        [view intrinsicContentSize] : NSMakeSize(-1, -1);
    NSSize frame = [view frame].size;
    return NSMakeSize(size.width >= 0 ? size.width : frame.width,
                      size.height >= 0 ? size.height : frame.height);
}

@implementation NSGridView {
    NSMutableArray *_rows;
    NSInteger _columns;
}
+ (instancetype)gridViewWithViews:(NSArray *)views {
    return [[[self alloc] initWithViews:views] autorelease];
}
- (instancetype)initWithViews:(NSArray *)views {
    if (!(self = [super initWithFrame:NSZeroRect])) return nil;
    _rowSpacing = 6;
    _columnSpacing = 6;
    _rows = [[NSMutableArray alloc] init];
    for (NSArray *viewsInRow in views) _columns = MAX(_columns, (NSInteger)[viewsInRow count]);
    for (NSArray *viewsInRow in views) {
        NSGridRow *row = [[[NSGridRow alloc] init] autorelease];
        row.owner = self;
        row.cells = [NSMutableArray arrayWithCapacity:(NSUInteger)_columns];
        for (NSInteger column = 0; column < _columns; column++) {
            NSGridCell *cell = [[[NSGridCell alloc] init] autorelease];
            if (column < [viewsInRow count]) {
                NSView *view = [viewsInRow objectAtIndex:(NSUInteger)column];
                if ([view isKindOfClass:[NSView class]]) {
                    cell.contentView = view;
                    [self addSubview:view];
                }
            }
            [row.cells addObject:cell];
        }
        [_rows addObject:row];
    }
    [self gridChanged];
    return self;
}
- (BOOL)isFlipped { return YES; }
- (NSInteger)numberOfRows { return [_rows count]; }
- (NSInteger)numberOfColumns { return _columns; }
- (NSGridRow *)rowAtIndex:(NSInteger)index { return [_rows objectAtIndex:(NSUInteger)index]; }
- (NSGridCell *)cellAtColumnIndex:(NSInteger)column rowIndex:(NSInteger)row {
    return [[[self rowAtIndex:row] cells] objectAtIndex:(NSUInteger)column];
}
- (void)moveColumnAtIndex:(NSInteger)from toIndex:(NSInteger)to {
    if (from == to || from < 0 || from >= _columns || to < 0 || to >= _columns) return;
    for (NSGridRow *row in _rows) {
        NSMutableArray *cells = row.cells;
        NSGridCell *cell = [[cells objectAtIndex:(NSUInteger)from] retain];
        [cells removeObjectAtIndex:(NSUInteger)from];
        [cells insertObject:cell atIndex:(NSUInteger)to];
        [cell release];
    }
    [self gridChanged];
}
- (void)setRowSpacing:(CGFloat)spacing { _rowSpacing = MAX(0, spacing); [self gridChanged]; }
- (void)setColumnSpacing:(CGFloat)spacing { _columnSpacing = MAX(0, spacing); [self gridChanged]; }
- (void)setRowAlignment:(NSInteger)alignment { _rowAlignment = alignment; [self gridChanged]; }
- (void)gridChanged { [self gridSizeAndLayout:YES]; }
- (NSSize)gridSizeAndLayout:(BOOL)layout {
    NSMutableArray *widths = [NSMutableArray arrayWithCapacity:(NSUInteger)_columns];
    for (NSInteger column = 0; column < _columns; column++) [widths addObject:@0];
    NSMutableArray *heights = [NSMutableArray arrayWithCapacity:[_rows count]];
    NSUInteger visible = 0;
    for (NSGridRow *row in _rows) {
        CGFloat height = 0;
        if (!row.hidden) {
            visible++;
            for (NSUInteger column = 0; column < [row.cells count]; column++) {
                NSGridCell *cell = [row.cells objectAtIndex:column];
                NSSize size = GridDesiredSize(cell.contentView);
                CGFloat oldWidth = [[widths objectAtIndex:column] doubleValue];
                [widths replaceObjectAtIndex:column withObject:@(MAX(oldWidth, size.width))];
                height = MAX(height, size.height);
            }
        }
        [heights addObject:@(height)];
    }
    CGFloat totalWidth = _columns > 1 ? (_columns - 1) * self.columnSpacing : 0;
    for (NSNumber *width in widths) totalWidth += [width doubleValue];

    CGFloat y = 0;
    for (NSUInteger index = 0; index < [_rows count]; index++) {
        NSGridRow *row = [_rows objectAtIndex:index];
        if (row.hidden) continue;
        CGFloat height = [[heights objectAtIndex:index] doubleValue];
        if (layout) {
            CGFloat x = 0;
            for (NSUInteger column = 0; column < [row.cells count]; column++) {
                NSGridCell *cell = [row.cells objectAtIndex:column];
                NSSize size = GridDesiredSize(cell.contentView);
                CGFloat width = [[widths objectAtIndex:column] doubleValue];
                [cell.contentView setFrame:NSMakeRect(x, y + (height - size.height) * 0.5, width, size.height)];
                x += width + self.columnSpacing;
            }
        }
        y += height + self.rowSpacing;
    }
    return NSMakeSize(totalWidth, visible ? y - self.rowSpacing : 0);
}
- (NSSize)intrinsicContentSize { return [self gridSizeAndLayout:NO]; }
- (void)setFrameSize:(NSSize)size {
    [super setFrameSize:size];
    [self gridChanged];
}
- (void)dealloc {
    for (NSGridRow *row in _rows) row.owner = nil;
    [_rows release];
    [super dealloc];
}
@end

NSString * const NSWorkspaceWillSleepNotification = @"NSWorkspaceWillSleepNotification";

@interface NSNib (PDVersionedNibArchives)
- (instancetype)pd_initWithContentsOfFile:(NSString *)file;
@end

@implementation NSNib (PDVersionedNibArchives)
+ (void)load {
    Method current = class_getInstanceMethod(self, @selector(initWithContentsOfFile:));
    Method versioned = class_getInstanceMethod(self, @selector(pd_initWithContentsOfFile:));
    if (current && versioned) method_exchangeImplementations(current, versioned);
}
- (instancetype)pd_initWithContentsOfFile:(NSString *)file {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL directory = NO;
    if ([fm fileExistsAtPath:file isDirectory:&directory] && directory) {
        NSOperatingSystemVersion runtime = [[NSProcessInfo processInfo] operatingSystemVersion];
        NSInteger version = runtime.majorVersion * 10000 + runtime.minorVersion * 100 + runtime.patchVersion;
        NSInteger best = -1;
        NSString *resource = nil;
        for (NSString *entry in [fm contentsOfDirectoryAtPath:file error:NULL]) {
            if (![entry hasPrefix:@"keyedobjects-"] || ![[entry pathExtension] isEqualToString:@"nib"]) continue;
            NSString *suffix = [[entry stringByDeletingPathExtension] substringFromIndex:13];
            if (![suffix length] || [suffix rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location != NSNotFound) continue;
            NSInteger candidate = [suffix integerValue];
            if (candidate <= version && candidate > best) {
                best = candidate;
                resource = entry;
            }
        }
        if (resource) file = [file stringByAppendingPathComponent:resource];
    }
    return [self pd_initWithContentsOfFile:file];
}
@end

@interface PDNibArchiveUnarchiver : NSCoder
- (instancetype)initForReadingWithData:(NSData *)data;
@end

static id NewNibDecoder(id old, SEL selector, NSData *data) {
    (void)selector;
    [old release];
    return [[PDNibArchiveUnarchiver alloc] initForReadingWithData:data];
}

@interface PDNibDecoderInstall : NSObject
@end
@implementation PDNibDecoderInstall
+ (void)load {
    Class original = NSClassFromString(@"NSNibArchiveUnarchiver");
    SEL initializer = @selector(initForReadingWithData:);
    Method method = class_getInstanceMethod(original, initializer);
    if (method) class_replaceMethod(original, initializer, (IMP)NewNibDecoder, method_getTypeEncoding(method));
}
@end

static char MinimumFullscreenSize;
static char MaximumFullscreenSize;

@interface NSWindow (PDFullscreenSize)
- (NSSize)minFullScreenContentSize;
- (void)setMinFullScreenContentSize:(NSSize)size;
- (NSSize)maxFullScreenContentSize;
- (void)setMaxFullScreenContentSize:(NSSize)size;
@end

@implementation NSWindow (PDFullscreenSize)
- (NSSize)minFullScreenContentSize {
    NSValue *value = objc_getAssociatedObject(self, &MinimumFullscreenSize);
    return value ? [value sizeValue] : [self contentMinSize];
}
- (void)setMinFullScreenContentSize:(NSSize)size {
    objc_setAssociatedObject(self, &MinimumFullscreenSize, [NSValue valueWithSize:size],
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (NSSize)maxFullScreenContentSize {
    NSValue *value = objc_getAssociatedObject(self, &MaximumFullscreenSize);
    return value ? [value sizeValue] : [self contentMaxSize];
}
- (void)setMaxFullScreenContentSize:(NSSize)size {
    objc_setAssociatedObject(self, &MaximumFullscreenSize, [NSValue valueWithSize:size],
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end
