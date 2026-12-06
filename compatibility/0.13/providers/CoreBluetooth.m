#import <Foundation/NSArray.h>
#import <Foundation/NSData.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSObject.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>
#include <stdint.h>

NSString * const CBAdvertisementDataLocalNameKey = @"kCBAdvDataLocalName";
NSString * const CBAdvertisementDataManufacturerDataKey = @"kCBAdvDataManufacturerData";
NSString * const CBAdvertisementDataOverflowServiceUUIDsKey = @"kCBAdvDataOverflowServiceUUIDs";
NSString * const CBAdvertisementDataServiceDataKey = @"kCBAdvDataServiceData";
NSString * const CBAdvertisementDataServiceUUIDsKey = @"kCBAdvDataServiceUUIDs";
NSString * const CBAdvertisementDataTxPowerLevelKey = @"kCBAdvDataTxPowerLevel";
NSString * const CBCentralManagerScanOptionAllowDuplicatesKey = @"kCBScanOptionAllowDuplicates";

enum { CBManagerStateUnsupported = 2, CBManagerAuthorizationRestricted = 1 };

@interface CBCentralManager : NSObject
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue options:(NSDictionary *)options;
@end
@interface CBPeripheralManager : NSObject
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue options:(NSDictionary *)options;
@end
@interface NSObject (OpenMacBluetoothCallbacks)
- (void)centralManagerDidUpdateState:(CBCentralManager *)manager;
- (void)peripheralManagerDidUpdateState:(CBPeripheralManager *)manager;
@end

@implementation CBCentralManager
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue
{
    return [self initWithDelegate:delegate queue:queue options:nil];
}
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue options:(NSDictionary *)options
{
    (void)options;
    self = [super init];
    if (self && [delegate respondsToSelector:@selector(centralManagerDidUpdateState:)]) {
        dispatch_async(queue ?: dispatch_get_main_queue(), ^{
            [delegate centralManagerDidUpdateState:self];
        });
    }
    return self;
}
+ (NSInteger)authorization { return CBManagerAuthorizationRestricted; }
- (NSInteger)state { return CBManagerStateUnsupported; }
- (BOOL)isScanning { return NO; }
- (NSArray *)retrievePeripheralsWithIdentifiers:(NSArray *)identifiers
{
    (void)identifiers;
    return [NSArray array];
}
- (NSArray *)retrieveConnectedPeripheralsWithServices:(NSArray *)services
{
    (void)services;
    return [NSArray array];
}
- (void)scanForPeripheralsWithServices:(NSArray *)services options:(NSDictionary *)options
{
    (void)services;
    (void)options;
}
- (void)stopScan {}
@end

@implementation CBPeripheralManager
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue
{
    return [self initWithDelegate:delegate queue:queue options:nil];
}
- (instancetype)initWithDelegate:(id)delegate queue:(dispatch_queue_t)queue options:(NSDictionary *)options
{
    (void)options;
    self = [super init];
    if (self && [delegate respondsToSelector:@selector(peripheralManagerDidUpdateState:)]) {
        dispatch_async(queue ?: dispatch_get_main_queue(), ^{
            [delegate peripheralManagerDidUpdateState:self];
        });
    }
    return self;
}
+ (NSInteger)authorization { return CBManagerAuthorizationRestricted; }
- (NSInteger)state { return CBManagerStateUnsupported; }
- (BOOL)isAdvertising { return NO; }
- (void)stopAdvertising {}
@end

@interface CBUUID : NSObject <NSCopying>
@end

static int hexDigit(unichar c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

@implementation CBUUID {
    NSData *_data;
}
+ (instancetype)UUIDWithData:(NSData *)data
{
    NSUInteger n = [data length];
    if (n != 2 && n != 4 && n != 16) return nil;
    CBUUID *value = [[self alloc] init];
    value->_data = [data copy];
    return [value autorelease];
}
+ (instancetype)UUIDWithString:(NSString *)string
{
    NSUInteger n = [string length], used = 0;
    if (n != 4 && n != 8 && n != 36) return nil;
    uint8_t bytes[16];
    for (NSUInteger i = 0; i < n;) {
        if (n == 36 && (i == 8 || i == 13 || i == 18 || i == 23)) {
            if ([string characterAtIndex:i++] != '-') return nil;
        }
        int high = hexDigit([string characterAtIndex:i++]);
        int low = hexDigit([string characterAtIndex:i++]);
        if (high < 0 || low < 0) return nil;
        bytes[used++] = (uint8_t)((high << 4) | low);
    }
    return [self UUIDWithData:[NSData dataWithBytes:bytes length:used]];
}
- (NSData *)data { return _data; }
- (NSString *)UUIDString
{
    const uint8_t *bytes = [_data bytes];
    NSUInteger n = [_data length];
    NSMutableString *string = [NSMutableString string];
    for (NSUInteger i = 0; i < n; ++i) {
        if (n == 16 && (i == 4 || i == 6 || i == 8 || i == 10)) [string appendString:@"-"];
        [string appendFormat:@"%02X", (unsigned)bytes[i]];
    }
    return string;
}
- (id)copyWithZone:(NSZone *)zone
{
    (void)zone;
    return [self retain];
}
- (BOOL)isEqual:(id)value
{
    return self == value || ([value isKindOfClass:[CBUUID class]] &&
        [_data isEqual:((CBUUID *)value)->_data]);
}
- (NSUInteger)hash { return [_data hash]; }
- (void)dealloc
{
    [_data release];
    [super dealloc];
}
@end
