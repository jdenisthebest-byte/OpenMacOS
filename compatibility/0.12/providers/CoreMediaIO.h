#pragma once

#include <stdint.h>

#define CMIO_FOURCC(a, b, c, d) ((a) << 24 | (b) << 16 | (c) << 8 | (d))

enum {
    kCMIOObjectSystemObject = 1,
    kCMIOObjectPropertyScopeGlobal = CMIO_FOURCC('g', 'l', 'o', 'b'),
    kCMIOObjectPropertyElementMain = 0,
    kCMIOHardwarePropertyDevices = CMIO_FOURCC('d', 'e', 'v', '#'),
    kCMIOHardwareBadObjectError = CMIO_FOURCC('!', 'o', 'b', 'j'),
    kCMIOHardwareUnknownPropertyError = CMIO_FOURCC('w', 'h', 'o', '?'),
    kCMIOHardwareIllegalOperationError = CMIO_FOURCC('n', 'o', 'p', 'e')
};

typedef struct {
    uint32_t mSelector;
    uint32_t mScope;
    uint32_t mElement;
} CMIOObjectPropertyAddress;

uint8_t CMIOObjectHasProperty(uint32_t object, const CMIOObjectPropertyAddress *address);
int32_t CMIOObjectGetPropertyDataSize(uint32_t object, const CMIOObjectPropertyAddress *address,
                                      uint32_t qualifierSize, const void *qualifier, uint32_t *size);
int32_t CMIOObjectGetPropertyData(uint32_t object, const CMIOObjectPropertyAddress *address,
                                  uint32_t qualifierSize, const void *qualifier, uint32_t size,
                                  uint32_t *used, void *data);
