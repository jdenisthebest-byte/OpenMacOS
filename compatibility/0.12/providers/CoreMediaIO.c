#include "CoreMediaIO.h"

static int32_t device_list_status(uint32_t object, const CMIOObjectPropertyAddress *address)
{
    if (object != kCMIOObjectSystemObject) {
        return kCMIOHardwareBadObjectError;
    }
    if (!address) {
        return kCMIOHardwareIllegalOperationError;
    }
    if (address->mSelector != kCMIOHardwarePropertyDevices ||
        address->mScope != kCMIOObjectPropertyScopeGlobal ||
        address->mElement != kCMIOObjectPropertyElementMain) {
        return kCMIOHardwareUnknownPropertyError;
    }
    return 0;
}

uint8_t CMIOObjectHasProperty(uint32_t object, const CMIOObjectPropertyAddress *address)
{
    return device_list_status(object, address) == 0;
}

int32_t CMIOObjectGetPropertyDataSize(uint32_t object, const CMIOObjectPropertyAddress *address,
                                      uint32_t qualifierSize, const void *qualifier, uint32_t *size)
{
    (void)qualifier;
    if (!size || qualifierSize != 0) {
        return kCMIOHardwareIllegalOperationError;
    }

    // The guest has no CoreMediaIO device registry. Its supported device list is empty.
    *size = 0;
    return device_list_status(object, address);
}

int32_t CMIOObjectGetPropertyData(uint32_t object, const CMIOObjectPropertyAddress *address,
                                  uint32_t qualifierSize, const void *qualifier, uint32_t size,
                                  uint32_t *used, void *data)
{
    if (size != 0 && !data) {
        return kCMIOHardwareIllegalOperationError;
    }
    return CMIOObjectGetPropertyDataSize(object, address, qualifierSize, qualifier, used);
}
