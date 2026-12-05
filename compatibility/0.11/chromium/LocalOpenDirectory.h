#ifndef OPENMAC_LOCAL_DIRECTORY_H
#define OPENMAC_LOCAL_DIRECTORY_H

#import <Foundation/NSArray.h>
#import <Foundation/NSError.h>
#import <Foundation/NSString.h>
#include <stdint.h>

extern NSString * const kODAttributeTypeAllAttributes;
extern NSString * const kODAttributeTypeAltSecurityIdentities;
extern NSString * const kODAttributeTypeMetaRecordName;
extern NSString * const kODAttributeTypeRecordName;
extern NSString * const kODRecordTypeUsers;

enum { kODNodeTypeLocalNodes = 0x2200, kODNodeTypeAuthentication = 0x2201, kODMatchEqualTo = 0x2001 };

@interface ODSession : NSObject
+ (instancetype)defaultSession;
@end

@interface ODNode : NSObject
+ (instancetype)nodeWithSession:(ODSession *)session type:(uint32_t)type error:(NSError **)error;
@end

@interface ODRecord : NSObject
- (NSString *)recordName;
- (NSString *)recordType;
- (NSArray *)valuesForAttribute:(NSString *)attribute error:(NSError **)error;
@end

@interface ODQuery : NSObject
+ (instancetype)queryWithNode:(ODNode *)node forRecordTypes:(id)types attribute:(NSString *)attribute
                  matchType:(uint32_t)match queryValues:(id)values returnAttributes:(id)attributes
              maximumResults:(NSInteger)maximum error:(NSError **)error;
- (NSArray *)resultsAllowingPartial:(BOOL)partial error:(NSError **)error;
@end

#endif
