/* Narrow, fail-closed implementation of the Sparkle legacy DSA transform pipeline.
   Uses existing LibTomCrypt/LibTomMath verification, not a signature bypass. */
#import "SecurityCompat.h"
#import <CoreFoundation/CFNumber.h>
#import <CoreFoundation/CFRuntime.h>
#import <Foundation/NSStream.h>
#include <tomcrypt.h>
#include <pthread.h>
#include <string.h>

const CFStringRef kSecDigestSHA1 = CFSTR("SHA1 Digest");
const CFStringRef kSecTransformInputAttributeName = CFSTR("INPUT");
const CFStringRef kSecTransformOutputAttributeName = CFSTR("OUTPUT");

enum { keyKind=1, readKind, shaKind, verifyKind, groupKind };
enum { invalidParam=-50, unimplemented=-4, invalidData=-26275 };
typedef struct {
    CFRuntimeBase base;
    unsigned kind;
    CFTypeRef first, second, third;
    Boolean used;
} Node;
static CFTypeID nodeType;
static pthread_once_t prepareOnce = PTHREAD_ONCE_INIT;
static pthread_mutex_t graphLock = PTHREAD_MUTEX_INITIALIZER;

static void finalize(CFTypeRef value) {
    const Node *n = value;
    if (n->first) CFRelease(n->first);
    if (n->second) CFRelease(n->second);
    if (n->third) CFRelease(n->third);
}
static const CFRuntimeClass nodeClass = {
    .version=0, .className="PureDarwinSecurityTransform", .finalize=finalize,
};
static void prepare(void) {
    ltc_mp = ltm_desc;
    nodeType = _CFRuntimeRegisterClass(&nodeClass);
}
static Node *make(unsigned kind, CFTypeRef first, CFTypeRef second) {
    pthread_once(&prepareOnce,prepare);
    if (!nodeType) return NULL;
    Node *n = (Node *)_CFRuntimeCreateInstance(kCFAllocatorDefault,nodeType,
        sizeof(Node)-sizeof(CFRuntimeBase),NULL);
    if (!n) return NULL;
    n->kind = kind;
    n->first = first ? CFRetain(first) : NULL;
    n->second = second ? CFRetain(second) : NULL;
    n->third = NULL;
    n->used = false;
    return n;
}
static Node *node(CFTypeRef ref, unsigned kind) {
    pthread_once(&prepareOnce,prepare);
    if (!ref || !nodeType || CFGetTypeID(ref)!=nodeType) return NULL;
    Node *n=(Node *)ref;
    return !kind || n->kind==kind ? n : NULL;
}
static CFTypeRef fail(CFErrorRef *error, CFIndex code, CFStringRef reason) {
    if (error) {
        const void *keys[]={kCFErrorDescriptionKey};
        const void *values[]={reason};
        CFDictionaryRef detail=CFDictionaryCreate(NULL,keys,values,1,
            &kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
        *error=CFErrorCreate(NULL, CFSTR("PureDarwin.Security.Transform"),code,detail);
        if(detail) CFRelease(detail);
    }
    return NULL;
}
typedef struct { const unsigned char *ptr; size_t n; } Slice;
static Boolean take(Slice *s, unsigned tag, Slice *result) {
    if (s->n<2 || *s->ptr++!=tag) return false;
    size_t len=*s->ptr++; s->n-=2;
    if (len>=128) {
        size_t k=len&127;
        if (!k || k>2 || k>s->n || !*s->ptr) return false;
        len=0;
        for (size_t i=0;i<k;i++) len=(len<<8)|*s->ptr++;
        s->n-=k;
        if (len<128) return false;
    }
    if (len>s->n) return false;
    *result=(Slice){s->ptr,len};
    s->ptr+=len; s->n-=len;
    return true;
}
static Boolean posint(Slice *s, Slice *r) {
    return take(s,2,r) && r->n && !(r->ptr[0]&128) &&
      (r->ptr[0] || (r->n>1 && (r->ptr[1]&128)));
}
static Boolean spki(const unsigned char *data, size_t length) {
    static const unsigned char dsaOID[]={0x2a,0x86,0x48,0xce,0x38,0x04,0x01};
    Slice all={data,length}, seq, algo, oid, params, bits, p,q,g,y;
    if (!take(&all,0x30,&seq) || all.n || !take(&seq,0x30,&algo) ||
        !take(&algo,6,&oid) || oid.n!=sizeof(dsaOID) || memcmp(oid.ptr,dsaOID,oid.n) ||
        !take(&algo,0x30,&params) || algo.n || !posint(&params,&p) ||
        !posint(&params,&q) || !posint(&params,&g) || params.n ||
        !take(&seq,3,&bits) || seq.n || !bits.n || *bits.ptr++) return false;
    bits.n--;
    return p.n==129 && !p.ptr[0] && q.n==21 && !q.ptr[0] &&
        g.n<=129 && posint(&bits,&y) && y.n<=129 && !bits.n;
}
static Boolean signature_valid_der(CFDataRef sig) {
    CFIndex len=CFDataGetLength(sig);
    if (len<8 || len>48) return false;
    Slice all={CFDataGetBytePtr(sig),(size_t)len}, seq,r,s;
    return take(&all,0x30,&seq) && !all.n &&
        posint(&seq,&r) && r.n<=21 && posint(&seq,&s) && s.n<=21 && !seq.n;
}
static int space(unsigned char c) { return c==' ' || c=='\t' || c=='\r' || c=='\n'; }
static CFDataRef normalize_key(CFDataRef data) {
    const unsigned char *start=CFDataGetBytePtr(data);
    CFIndex len=CFDataGetLength(data);
    if (len<1 || len>4096) return NULL;
    const unsigned char *end=start+len;
    if (*start==0x30) return spki(start,(size_t)len) ? CFDataCreate(NULL,start,len) : NULL;
    while (start<end && space(*start)) start++;
    while (end>start && space(end[-1])) end--;
    const char begin[]="-----BEGIN PUBLIC KEY-----";
    const char finish[]="-----END PUBLIC KEY-----";
    size_t h=sizeof(begin)-1, f=sizeof(finish)-1;
    if ((size_t)(end-start)<=h+f || memcmp(start,begin,h) || memcmp(end-f,finish,f)) return NULL;
    unsigned char b64[4096], der[3072];
    size_t n=0;
    for (const unsigned char *p=start+h;p<end-f;p++) if (!space(*p)) b64[n++]=*p;
    unsigned long size=sizeof(der);
    if (base64_strict_decode(b64,(unsigned long)n,der,&size)!=CRYPT_OK || !spki(der,size)) return NULL;
    return CFDataCreate(NULL,der,(CFIndex)size);
}
int32_t SecItemImport(CFDataRef data, CFStringRef name, uint32_t *format, uint32_t *item, uint32_t flags,
    const void *keyParams, const void *keychain, CFArrayRef *result) {
    (void)name;
    if (!result) return invalidParam;
    *result=NULL;
    if (keyParams||keychain||flags||(format&&*format>1)||(item&&*item!=0&&*item!=2)) return unimplemented;
    if (!data||CFGetTypeID(data)!=CFDataGetTypeID()) return invalidParam;
    pthread_once(&prepareOnce,prepare);
    CFDataRef der=normalize_key(data);
    if (!der) return invalidData;
    dsa_key key;
    int status=dsa_import(CFDataGetBytePtr(der),(unsigned long)CFDataGetLength(der),&key);
    int valid=0;
    if (status==CRYPT_OK) {
        if (key.type==PK_PUBLIC) status=dsa_verify_key(&key,&valid);
        dsa_free(&key);
    }
    if (status!=CRYPT_OK || valid!=1) { CFRelease(der); return invalidData; }
    Node *ref=make(keyKind,der,NULL);
    CFRelease(der);
    if (!ref) return invalidData;
    const void *values[]={ref};
    *result=CFArrayCreate(NULL,values,1,&kCFTypeArrayCallBacks);
    CFRelease(ref);
    if (!*result) return invalidData;
    if (format) *format=1;
    if (item) *item=2;
    return 0;
}
CFTypeRef SecTransformCreateGroupTransform(void) { return make(groupKind,NULL,NULL); }
CFTypeRef SecTransformCreateReadTransformWithReadStream(CFReadStreamRef stream) {
    if (!stream || (CFGetTypeID(stream)!=CFReadStreamGetTypeID() &&
        ![(id)stream isKindOfClass:[NSInputStream class]])) return NULL;
    return make(readKind,stream,NULL);
}
CFTypeRef SecDigestTransformCreate(CFTypeRef algorithm, CFIndex length, CFErrorRef *error) {
    if (error) *error=NULL;
    if (!algorithm || !CFEqual(algorithm,kSecDigestSHA1) || (length!=20 && length!=0))
        return fail(error,unimplemented,CFSTR("Only legacy SHA-1 digest is supported"));
    return make(shaKind,NULL,NULL);
}
CFTypeRef SecVerifyTransformCreate(CFTypeRef key, CFDataRef sig, CFErrorRef *error) {
    if (error) *error=NULL;
    if (!node(key,keyKind)||!sig||CFGetTypeID(sig)!=CFDataGetTypeID()||!signature_valid_der(sig))
        return fail(error,invalidData,CFSTR("Invalid legacy DSA key or signature encoding"));
    CFDataRef snap=CFDataCreateCopy(NULL,sig);
    if(!snap) return fail(error,invalidData,CFSTR("Signature could not be copied"));
    Node *verify=make(verifyKind,key,snap);
    CFRelease(snap);
    return verify;
}
CFTypeRef SecTransformConnectTransforms(CFTypeRef source, CFStringRef output, CFTypeRef dest,
    CFStringRef input, CFTypeRef group, CFErrorRef *error) {
    if (error) *error=NULL;
    Node *src=node(source,0), *dst=node(dest,0), *g=node(group,groupKind);
    if (!src||!dst||!g || (output&&!CFEqual(output,kSecTransformOutputAttributeName)) ||
        (input&&!CFEqual(input,kSecTransformInputAttributeName)))
        return fail(error,invalidParam,CFSTR("Invalid transform connection"));
    pthread_mutex_lock(&graphLock);
    Boolean ok=false;
    if (!g->used && !g->first && !g->second && src->kind==readKind && dst->kind==shaKind) {
        g->first=CFRetain(src); g->second=CFRetain(dst); ok=true;
    } else if (!g->used && g->first && g->second==source && !g->third &&
        src->kind==shaKind && dst->kind==verifyKind) {
        g->third=CFRetain(dst); ok=true;
    }
    pthread_mutex_unlock(&graphLock);
    return ok ? group : fail(error,invalidParam,CFSTR("Expected read, digest, verify in order"));
}
static Boolean hash_stream(CFTypeRef source, unsigned char digest[20]) {
    hash_state h;
    if (sha1_init(&h)!=CRYPT_OK) return false;
    Boolean native=CFGetTypeID(source)==CFReadStreamGetTypeID();
    CFReadStreamRef cf=(CFReadStreamRef)source;
    NSInputStream *ns=(NSInputStream *)source;
    if (native ? CFReadStreamGetStatus(cf)!=kCFStreamStatusNotOpen : [ns streamStatus]!=NSStreamStatusNotOpen)
        return false;
    if (native) { if(!CFReadStreamOpen(cf)) return false; }
    else [ns open];
    Boolean complete=false;
    unsigned char buffer[16384];
    for (;;) {
        CFIndex n=native ? CFReadStreamRead(cf,buffer,sizeof(buffer)) : [ns read:buffer maxLength:sizeof(buffer)];
        if (!n) {
            complete=native ? CFReadStreamGetStatus(cf)==kCFStreamStatusAtEnd : [ns streamStatus]==NSStreamStatusAtEnd;
            break;
        }
        if (n<0 || n>(CFIndex)sizeof(buffer) || sha1_process(&h,buffer,(unsigned long)n)!=CRYPT_OK) break;
    }
    if (native) CFReadStreamClose(cf); else [ns close];
    return complete && sha1_done(&h,digest)==CRYPT_OK;
}
CFTypeRef SecTransformExecute(CFTypeRef transform, CFErrorRef *error) {
    if (error) *error=NULL;
    Node *g=node(transform,groupKind);
    if (!g) return fail(error,unimplemented,CFSTR("Only complete legacy verification groups can execute"));
    pthread_mutex_lock(&graphLock);
    Boolean ready=!g->used && g->first && g->second && g->third;
    if (ready) g->used=true;
    pthread_mutex_unlock(&graphLock);
    if (!ready) return fail(error,invalidParam,CFSTR("Verification group not connected or already used"));
    const Node *read=g->first, *verify=g->third, *keyRef=verify->first;
    CFDataRef der=keyRef->first, sig=verify->second;
    unsigned char digest[20];
    if (!hash_stream(read->first,digest))
        return fail(error,invalidData,CFSTR("Failed to read the complete verification stream"));
    dsa_key key;
    if (dsa_import(CFDataGetBytePtr(der),(unsigned long)CFDataGetLength(der),&key)!=CRYPT_OK)
        return fail(error,invalidData,CFSTR("Legacy DSA key could not be decoded"));
    int ok=0;
    int status=dsa_verify_hash(CFDataGetBytePtr(sig),(unsigned long)CFDataGetLength(sig),digest,sizeof(digest),&ok,&key);
    dsa_free(&key);
    if (status!=CRYPT_OK) return fail(error,invalidData,CFSTR("Legacy DSA verification rejected"));
    return CFRetain(ok==1 ? kCFBooleanTrue : kCFBooleanFalse);
}
