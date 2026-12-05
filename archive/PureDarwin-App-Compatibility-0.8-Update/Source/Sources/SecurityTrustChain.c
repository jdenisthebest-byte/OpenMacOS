#include <CoreFoundation/CoreFoundation.h>
#include <Security/SecTrust.h>

extern CFDataRef SecTrustSerialize(SecTrustRef trust, CFErrorRef *error);
extern SecTrustRef SecTrustDeserialize(CFDataRef data, CFErrorRef *error);

CFArrayRef SecTrustCopyCertificateChain(SecTrustRef trust) {
    if (!trust || !SecTrustEvaluateWithError(trust, NULL)) return NULL;
    // Use the existing trust engine's serialized snapshot to avoid reading
    // a changing chain from a trust object owned by the caller.
    CFDataRef data = SecTrustSerialize(trust, NULL);
    if (!data) return NULL;
    SecTrustRef snapshot = SecTrustDeserialize(data, NULL);
    CFRelease(data);
    if (!snapshot) return NULL;

    CFArrayRef certificates = NULL;
    SecTrustResultType result;
    if (SecTrustGetTrustResult(snapshot, &result) != errSecSuccess ||
        (result != kSecTrustResultUnspecified && result != kSecTrustResultProceed)) goto out;
    CFIndex count = SecTrustGetCertificateCount(snapshot);
    if (count <= 0) goto out;

    CFMutableArrayRef chain = CFArrayCreateMutable(kCFAllocatorDefault, count, &kCFTypeArrayCallBacks);
    if (!chain) goto out;
    for (CFIndex index = 0; index < count; index++) {
        SecCertificateRef certificate = SecTrustGetCertificateAtIndex(snapshot, index);
        if (!certificate) break;
        CFArrayAppendValue(chain, certificate);
    }
    if (CFArrayGetCount(chain) == count) certificates = CFArrayCreateCopy(kCFAllocatorDefault, chain);
    CFRelease(chain);
out:
    CFRelease(snapshot);
    return certificates;
}
