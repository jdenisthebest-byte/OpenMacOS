#pragma once
#include <CoreFoundation/CFArray.h>
#include <CoreFoundation/CFData.h>
#include <CoreFoundation/CFError.h>
#include <CoreFoundation/CFStream.h>
#include <stdint.h>
extern const CFStringRef kSecDigestSHA1, kSecTransformInputAttributeName, kSecTransformOutputAttributeName;
int32_t SecItemImport(CFDataRef data, CFStringRef name, uint32_t *format, uint32_t *item, uint32_t flags,
                      const void *keyParams, const void *keychain, CFArrayRef *result);
CFTypeRef SecTransformCreateGroupTransform(void);
CFTypeRef SecTransformCreateReadTransformWithReadStream(CFReadStreamRef stream);
CFTypeRef SecDigestTransformCreate(CFTypeRef algorithm, CFIndex digestLength, CFErrorRef *error);
CFTypeRef SecVerifyTransformCreate(CFTypeRef key, CFDataRef sig, CFErrorRef *error);
CFTypeRef SecTransformConnectTransforms(CFTypeRef source, CFStringRef output, CFTypeRef dest,
                                       CFStringRef input, CFTypeRef group, CFErrorRef *error);
CFTypeRef SecTransformExecute(CFTypeRef transform, CFErrorRef *error);
