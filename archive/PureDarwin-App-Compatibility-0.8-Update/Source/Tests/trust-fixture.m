#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <stdio.h>

extern CFArrayRef SecTrustCopyCertificateChain(SecTrustRef trust);

static SecCertificateRef Certificate(NSString *path) {
    NSData *contents = [NSData dataWithContentsOfFile:path];
    return contents ? SecCertificateCreateWithData(kCFAllocatorDefault, (CFDataRef)contents) : NULL;
}

static BOOL Verify(NSArray *certificates, NSArray *anchors, CFStringRef name, BOOL expected) {
    SecPolicyRef policy = SecPolicyCreateSSL(true, name);
    SecTrustRef trust = NULL;
    OSStatus status = SecTrustCreateWithCertificates((CFArrayRef)certificates, policy, &trust);
    CFRelease(policy);
    if (status != errSecSuccess || !trust) return NO;

    const Boolean network = false;
    if (SecTrustSetNetworkFetchAllowed(trust, network) != errSecSuccess ||
        SecTrustSetAnchorCertificates(trust, (CFArrayRef)anchors) != errSecSuccess ||
        SecTrustSetAnchorCertificatesOnly(trust, true) != errSecSuccess) {
        CFRelease(trust);
        return NO;
    }
    BOOL valid = SecTrustEvaluateWithError(trust, NULL);
    CFArrayRef chain = SecTrustCopyCertificateChain(trust);
    BOOL correct = valid == expected && (expected ? chain != NULL : chain == NULL);
    if (correct && chain) {
        correct = CFArrayGetCount(chain) == 2 && CFEqual(CFArrayGetValueAtIndex(chain, 0), [certificates objectAtIndex:0]) &&
                  CFEqual(CFArrayGetValueAtIndex(chain, 1), [anchors objectAtIndex:0]);
    }
    if (chain) CFRelease(chain);
    CFRelease(trust);
    return correct;
}

int main(void) {
    @autoreleasepool {
        SecCertificateRef root = Certificate(@"/opt/pd-probe/trust-root.der");
        SecCertificateRef leaf = Certificate(@"/opt/pd-probe/trust-leaf.der");
        if (!root || !leaf) return 1;
        BOOL passed = Verify(@[(id)leaf], @[(id)root], CFSTR("fixture.example.invalid"), YES) &&
                      Verify(@[(id)leaf], @[(id)root], CFSTR("wrong.example.invalid"), NO) &&
                      Verify(@[(id)leaf], @[], CFSTR("fixture.example.invalid"), NO);
        CFRelease(leaf);
        CFRelease(root);
        puts(passed ? "PD_TRUST_CHAIN_PASS verified chain, wrong hostname rejected, untrusted issuer rejected"
                    : "PD_TRUST_CHAIN_FAIL certificate verification or chain mismatch");
        return passed ? 0 : 1;
    }
}
