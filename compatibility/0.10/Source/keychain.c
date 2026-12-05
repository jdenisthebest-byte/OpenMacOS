#include <stdint.h>
#include <stdlib.h>

typedef struct OpaqueSecKeychain *SecKeychainRef;

typedef struct {
    uint32_t tag;
    uint32_t length;
    void *data;
} KeychainAttribute;

typedef struct {
    uint32_t count;
    KeychainAttribute *attr;
} KeychainAttributeList;

enum {
    errSecSuccess = 0,
    errSecParam = -50,
    errSecNoDefaultKeychain = -25307
};

int32_t SecKeychainCopyDomainDefault(int domain, SecKeychainRef *result)
{
    if (result == NULL) {
        return errSecParam;
    }
    *result = NULL;
    if (domain < 0 || domain > 3) {
        return errSecParam;
    }
    /* The OpenMac Security provider has no registered default preference keychain. */
    return errSecNoDefaultKeychain;
}

int32_t SecKeychainItemFreeContent(KeychainAttributeList *list, void *data)
{
    if (list != NULL) {
        if (list->count != 0 && list->attr == NULL) {
            return errSecParam;
        }
        for (uint32_t i = 0; i < list->count; i++) {
            free(list->attr[i].data);
            list->attr[i].data = NULL;
            list->attr[i].length = 0;
        }
    }
    free(data);
    return errSecSuccess;
}
