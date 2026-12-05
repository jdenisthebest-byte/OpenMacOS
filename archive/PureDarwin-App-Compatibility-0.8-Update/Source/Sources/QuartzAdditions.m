#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>

NSString * const kCAEmitterLayerLine = @"line";

@interface CAKeyframeAnimation : CABasicAnimation
@property (nonatomic, copy) NSArray *values;
@property (nonatomic, copy) NSArray *keyTimes;
@property (nonatomic, copy) NSArray *timingFunctions;
@property (nonatomic, copy) NSString *calculationMode;
@property (nonatomic) CGPathRef path;
@end

static void ReadPathEndpoint(void *info, const CGPathElement *element) {
    CGPoint *points = info;
    switch (element->type) {
    case kCGPathElementMoveToPoint:
        points[0] = element->points[0];
        points[1] = points[0];
        break;
    case kCGPathElementAddLineToPoint:
        points[1] = element->points[0];
        break;
    case kCGPathElementAddQuadCurveToPoint:
        points[1] = element->points[1];
        break;
    case kCGPathElementAddCurveToPoint:
        points[1] = element->points[2];
        break;
    default:
        break;
    }
}

@implementation CAKeyframeAnimation
- (void)setValues:(NSArray *)values {
    [_values autorelease];
    _values = [values copy];
    [self setFromValue:[values firstObject]];
    [self setToValue:[values lastObject]];
}
- (void)setPath:(CGPathRef)path {
    if (_path == path) return;
    if (_path) CGPathRelease(_path);
    _path = path ? CGPathCreateCopy(path) : NULL;
    if (_path) {
        CGPoint endpoints[] = {CGPointZero, CGPointZero};
        CGPathApply(_path, endpoints, ReadPathEndpoint);
        [self setFromValue:[NSValue valueWithPoint:endpoints[0]]];
        [self setToValue:[NSValue valueWithPoint:endpoints[1]]];
    }
}
- (void)dealloc {
    [_values release];
    [_keyTimes release];
    [_timingFunctions release];
    [_calculationMode release];
    if (_path) CGPathRelease(_path);
    [super dealloc];
}
@end

@interface CAEmitterCell : NSObject <NSCopying>
@property (nonatomic, copy) NSString *name;
@property (nonatomic, retain) id contents;
@property (nonatomic) CGColorRef color;
@property (nonatomic) float birthRate;
@property (nonatomic) float lifetime;
@property (nonatomic) float lifetimeRange;
@property (nonatomic) CGFloat velocity;
@property (nonatomic) CGFloat velocityRange;
@property (nonatomic) CGFloat emissionLongitude;
@property (nonatomic) CGFloat emissionRange;
@property (nonatomic) CGFloat xAcceleration;
@property (nonatomic) CGFloat yAcceleration;
@property (nonatomic) CGFloat spin;
@property (nonatomic) CGFloat spinRange;
@property (nonatomic) CGFloat scale;
@property (nonatomic) CGFloat scaleRange;
@property (nonatomic) CGFloat scaleSpeed;
@property (nonatomic) float alphaSpeed;
+ (instancetype)emitterCell;
@end

@implementation CAEmitterCell
+ (instancetype)emitterCell { return [[[self alloc] init] autorelease]; }
- (instancetype)init {
    if (!(self = [super init])) return nil;
    _scale = 1;
    return self;
}
- (void)setColor:(CGColorRef)color {
    if (color == _color) return;
    if (_color) CGColorRelease(_color);
    _color = color ? CGColorRetain(color) : NULL;
}
- (id)copyWithZone:(NSZone *)zone {
    CAEmitterCell *copy = [[[self class] allocWithZone:zone] init];
    for (NSString *key in @[@"name", @"contents", @"birthRate", @"lifetime", @"lifetimeRange",
        @"velocity", @"velocityRange", @"emissionLongitude", @"emissionRange", @"xAcceleration",
        @"yAcceleration", @"spin", @"spinRange", @"scale", @"scaleRange", @"scaleSpeed", @"alphaSpeed"]) {
        [copy setValue:[self valueForKey:key] forKey:key];
    }
    copy.color = self.color;
    return copy;
}
- (void)dealloc {
    [_name release];
    [_contents release];
    if (_color) CGColorRelease(_color);
    [super dealloc];
}
@end

typedef struct {
    NSUInteger cell;
    double born;
    double lifetime;
    CGPoint start;
    double vx, vy, spin, scale;
} PDParticle;

@interface CAEmitterLayer : CALayer
@property (nonatomic, copy) NSArray *emitterCells;
@property (nonatomic, copy) NSString *emitterShape;
@property (nonatomic) CGPoint emitterPosition;
@property (nonatomic) CGSize emitterSize;
@property (nonatomic) float birthRate;
@end

@interface CALayer (PDRenderer)
- (void)_setNeedsRender;
@end

static double Variation(void) { return (double)arc4random() / UINT32_MAX - 0.5; }

@implementation CAEmitterLayer {
    PDParticle _particles[256];
    NSUInteger _count;
    NSTimer *_timer;
    double _lastTick;
    double _fraction;
}
- (instancetype)init {
    if (!(self = [super init])) return nil;
    _birthRate = 1;
    return self;
}
- (void)setEmitterCells:(NSArray *)cells {
    if (_emitterCells == cells) return;
    [_emitterCells release];
    _emitterCells = [cells copy];
    _count = 0;
    _lastTick = 0;
    if ([cells count] && !_timer) {
        NSValue *reference = [NSValue valueWithNonretainedObject:self];
        _timer = [[NSTimer scheduledTimerWithTimeInterval:1.0 / 24.0
            target:[self class] selector:@selector(tickTimer:) userInfo:reference repeats:YES] retain];
    } else if (![cells count]) {
        [self stopTimer];
    }
}
+ (void)tickTimer:(NSTimer *)timer {
    CAEmitterLayer *layer = [[timer userInfo] nonretainedObjectValue];
    [layer tick];
}
- (void)stopTimer {
    [_timer invalidate];
    [_timer release];
    _timer = nil;
}
- (void)tick {
    double now = [NSDate timeIntervalSinceReferenceDate];
    double dt = _lastTick ? fmin(now - _lastTick, 0.1) : 1.0 / 24.0;
    _lastTick = now;
    for (NSUInteger i = 0; i < _count;) {
        if (now - _particles[i].born >= _particles[i].lifetime) _particles[i] = _particles[--_count];
        else i++;
    }
    for (NSUInteger i = 0; i < [_emitterCells count] && _count < 256; i++) {
        CAEmitterCell *cell = [_emitterCells objectAtIndex:i];
        double rate = fmax(self.birthRate * cell.birthRate, 0);
        double expected = rate * dt;
        if (!isfinite(expected) || expected <= 0) continue;
        NSUInteger amount = (NSUInteger)fmin(expected, 32);
        _fraction += expected - floor(expected);
        if (_fraction >= 1) {
            _fraction -= 1;
            amount++;
        }
        while (amount-- && _count < 256) {
            double direction = cell.emissionLongitude + cell.emissionRange * Variation();
            double velocity = cell.velocity + cell.velocityRange * Variation();
            PDParticle particle = {i, now, fmax(0.01, cell.lifetime + cell.lifetimeRange * Variation()),
                self.emitterPosition, cos(direction) * velocity, sin(direction) * velocity,
                cell.spin + cell.spinRange * Variation(), cell.scale + cell.scaleRange * Variation()};
            if ([self.emitterShape isEqualToString:kCAEmitterLayerLine]) particle.start.x += self.emitterSize.width * Variation();
            _particles[_count++] = particle;
        }
    }
    [self setNeedsDisplay];
    [self _setNeedsRender];
}
- (void)drawInContext:(CGContextRef)context {
    double now = [NSDate timeIntervalSinceReferenceDate];
    for (NSUInteger i = 0; i < _count; i++) {
        PDParticle p = _particles[i];
        CAEmitterCell *cell = [_emitterCells objectAtIndex:p.cell];
        double time = now - p.born;
        double scale = fmax(0, p.scale + cell.scaleSpeed * time);
        if (scale <= 0) continue;
        double x = p.start.x + p.vx * time + 0.5 * cell.xAcceleration * time * time;
        double y = p.start.y + p.vy * time + 0.5 * cell.yAcceleration * time * time;
        CGContextSaveGState(context);
        CGContextTranslateCTM(context, x, y);
        CGContextRotateCTM(context, p.spin * time);
        CGContextSetAlpha(context, fmin(1, fmax(0, 1 + time * cell.alphaSpeed)));
        CGContextScaleCTM(context, scale, scale);
        if (cell.contents) {
            CGImageRef image = (CGImageRef)cell.contents;
            CGFloat width = CGImageGetWidth(image), height = CGImageGetHeight(image);
            CGContextDrawImage(context, CGRectMake(-width / 2, -height / 2, width, height), image);
        } else if (cell.color) {
            CGContextSetFillColorWithColor(context, cell.color);
            CGContextFillRect(context, CGRectMake(-3, -3, 6, 6));
        }
        CGContextRestoreGState(context);
    }
}
- (void)dealloc {
    [self stopTimer];
    [_emitterCells release];
    [_emitterShape release];
    [super dealloc];
}
@end
