#pragma once
#include <stddef.h>

typedef struct evp_md_ctx_st *CCDigestRef;
typedef struct evp_md_st EVP_MD;
enum { kCCDigestSHA1, kCCDigestSHA256, kCCDigestSHA512 };

const EVP_MD *EVP_get_digestbyname(const char *);
CCDigestRef EVP_MD_CTX_new(void);
void EVP_MD_CTX_free(CCDigestRef);
int EVP_DigestInit_ex(CCDigestRef, const EVP_MD *, void *);
int EVP_DigestUpdate(CCDigestRef, const void *, size_t);
int EVP_DigestFinal_ex(CCDigestRef, unsigned char *, unsigned int *);

static inline CCDigestRef CCDigestCreate(unsigned algorithm) {
    static const char *const algorithms[] = {"SHA1", "SHA256", "SHA512"};
    if (algorithm >= sizeof(algorithms) / sizeof(algorithms[0])) return NULL;
    const EVP_MD *type = EVP_get_digestbyname(algorithms[algorithm]);
    if (!type) return NULL;
    CCDigestRef context = EVP_MD_CTX_new();
    if (!context || EVP_DigestInit_ex(context, type, NULL) != 1) {
        EVP_MD_CTX_free(context);
        return NULL;
    }
    return context;
}

static inline int CCDigestUpdate(CCDigestRef context, const void *bytes, size_t size) {
    return context && EVP_DigestUpdate(context, bytes, size) == 1 ? 0 : -1;
}

static inline int CCDigestFinal(CCDigestRef context, void *digest) {
    unsigned int size;
    return context && EVP_DigestFinal_ex(context, digest, &size) == 1 ? 0 : -1;
}

static inline void CCDigestDestroy(CCDigestRef context) {
    EVP_MD_CTX_free(context);
}
