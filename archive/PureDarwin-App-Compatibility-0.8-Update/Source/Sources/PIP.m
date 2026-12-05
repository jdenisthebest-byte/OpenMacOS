#import <AppKit/AppKit.h>
#include <math.h>

@interface PIPPlaybackState : NSObject
@end

@interface PIPMutablePlaybackState : PIPPlaybackState
@property NSTimeInterval contentDuration;
@property NSInteger contentType;
@property (readonly) double playbackRate;
@property (readonly) NSTimeInterval elapsedTime;
@property (readonly) NSInteger timeControlStatus;
- (void)setPlaybackRate:(double)rate elapsedTime:(NSTimeInterval)time timeControlStatus:(NSInteger)status;
@end

@implementation PIPPlaybackState
@end

@implementation PIPMutablePlaybackState
- (void)setPlaybackRate:(double)rate elapsedTime:(NSTimeInterval)time timeControlStatus:(NSInteger)status {
    _playbackRate = rate;
    _elapsedTime = time;
    _timeControlStatus = status;
}
@end

@class PIPViewController;
@protocol PIPViewControllerDelegate <NSObject>
@optional
- (void)pipWillClose:(PIPViewController *)pip;
- (void)pipDidClose:(PIPViewController *)pip;
- (void)pipActionPlay:(PIPViewController *)pip;
- (void)pipActionPause:(PIPViewController *)pip;
@end

@interface PIPViewController : NSViewController
@property (nonatomic, copy) NSString *name;
@property (assign) id<PIPViewControllerDelegate> delegate;
@property (assign) NSWindow *replacementWindow;
@property NSRect replacementRect;
@property (nonatomic) BOOL playing;
@property (nonatomic) NSSize aspectRatio;
- (void)presentViewControllerAsPictureInPicture:(NSViewController *)controller;
- (void)dismissViewController:(NSViewController *)controller;
- (void)updatePlaybackStateUsingBlock:(void (^)(PIPMutablePlaybackState *))block;
@end

@implementation PIPViewController {
    NSPanel *_panel;
    NSViewController *_player;
    PIPMutablePlaybackState *_state;
    NSButton *_transport;
}
- (void)loadView {
    [self setView:[[[NSView alloc] initWithFrame:NSMakeRect(0, 0, 400, 250)] autorelease]];
}
- (void)setName:(NSString *)name {
    if (_name == name) return;
    [_name release];
    _name = [name copy];
    if (_panel) [_panel setTitle:_name ?: @"Picture in Picture"];
}
- (void)setPlaying:(BOOL)playing {
    _playing = playing;
    [_transport setTitle:playing ? @"Pause" : @"Play"];
}
- (void)setAspectRatio:(NSSize)ratio {
    _aspectRatio = ratio;
    if (ratio.width > 0 && ratio.height > 0 && isfinite(ratio.width) && isfinite(ratio.height))
        [_panel setContentAspectRatio:ratio];
}
- (void)togglePlayback:(id)sender {
    id<PIPViewControllerDelegate> delegate = self.delegate;
    if (self.playing) {
        if ([delegate respondsToSelector:@selector(pipActionPause:)]) [delegate pipActionPause:self];
    } else if ([delegate respondsToSelector:@selector(pipActionPlay:)]) {
        [delegate pipActionPlay:self];
    }
}
- (void)presentViewControllerAsPictureInPicture:(NSViewController *)controller {
    if (_panel || !controller) return;
    NSView *content = [self view];
    NSSize ratio = self.aspectRatio;
    CGFloat height = ratio.width > 0 && ratio.height > 0 ? 400.0 * ratio.height / ratio.width : 225.0;
    if (!isfinite(height) || height < 110 || height > 520) height = 225.0;
    NSRect frame = NSMakeRect(0, 0, 400, height + 28);
    [content setFrame:frame];
    _player = [controller retain];
    NSView *video = [controller view];
    [video setFrame:NSMakeRect(0, 28, frame.size.width, height)];
    [video setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    [content addSubview:video];
    _transport = [[NSButton alloc] initWithFrame:NSMakeRect(8, 2, 82, 25)];
    [_transport setTitle:self.playing ? @"Pause" : @"Play"];
    [_transport setTarget:self];
    [_transport setAction:@selector(togglePlayback:)];
    [content addSubview:_transport];

    _panel = [[NSPanel alloc] initWithContentRect:frame
        styleMask:NSTitledWindowMask | NSClosableWindowMask | NSResizableWindowMask | NSUtilityWindowMask
        backing:NSBackingStoreBuffered defer:NO];
    [_panel setFloatingPanel:YES];
    [_panel setHidesOnDeactivate:NO];
    [_panel setReleasedWhenClosed:NO];
    [_panel setMinSize:NSMakeSize(180, 120)];
    [_panel setTitle:self.name ?: @"Picture in Picture"];
    [_panel setContentView:content];
    [self setAspectRatio:ratio];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(panelWillClose:)
        name:NSWindowWillCloseNotification object:_panel];
    [self viewWillAppear];
    [_panel center];
    [_panel orderFront:self];
    [self viewDidAppear];
}
- (void)dismissViewController:(NSViewController *)controller {
    if (controller == _player) [_panel close];
}
- (void)panelWillClose:(NSNotification *)notice {
    [self retain];
    id<PIPViewControllerDelegate> delegate = self.delegate;
    if ([delegate respondsToSelector:@selector(pipWillClose:)]) [delegate pipWillClose:self];
    [self viewWillDisappear];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:NSWindowWillCloseNotification object:_panel];
    [[_player view] removeFromSuperview];
    [_player release];
    _player = nil;
    [_transport removeFromSuperview];
    [_transport release];
    _transport = nil;
    [_panel autorelease];
    _panel = nil;
    [self viewDidDisappear];
    if ([delegate respondsToSelector:@selector(pipDidClose:)]) [delegate pipDidClose:self];
    [self release];
}
- (void)updatePlaybackStateUsingBlock:(void (^)(PIPMutablePlaybackState *))block {
    if (!block) return;
    if (!_state) _state = [PIPMutablePlaybackState new];
    block(_state);
    self.playing = _state.playbackRate != 0 && _state.timeControlStatus != 0;
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_panel orderOut:self];
    [_panel release];
    [_player release];
    [_transport release];
    [_state release];
    [_name release];
    [super dealloc];
}
@end
