#import "SecurityCompat.h"
#import <CoreFoundation/CFNumber.h>
#import <Foundation/NSString.h>
#import <Foundation/NSStream.h>
#import <Foundation/NSData.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int32_t SecRandomCopyBytes(void *random, size_t n, uint8_t *data);
static const char *dir="/opt/pd-probe/security-fixtures/";
#define CHECK(a) do { if (!(a)) { fprintf(stderr, "PD_SECURITY_FAIL line %d: %s\n",__LINE__, #a); exit(2); } } while(0)
static void path(char out[512],const char *file) {
    int n=snprintf(out,512,"%s%s",dir,file);
    CHECK(n>0&&n<512);
}
static CFDataRef data(const char *file) {
    char p[512]; path(p,file);
    @autoreleasepool {
        NSData *bytes=[NSData dataWithContentsOfFile:[NSString stringWithUTF8String:p]];
        CHECK(bytes && [bytes length]>0 && [bytes length]<8192);
        return CFDataCreate(NULL,[bytes bytes],(CFIndex)[bytes length]);
    }
}
static CFTypeRef import(const char *name) {
    CFDataRef d=data(name); CFArrayRef items=NULL;
    uint32_t format=1,item=2;
    CHECK(SecItemImport(d,NULL,&format,&item,0,NULL,NULL,&items)==0);
    CHECK(format==1 && item==2 && items && CFArrayGetCount(items)==1);
    CFTypeRef key=CFRetain(CFArrayGetValueAtIndex(items,0));
    CFRelease(items);CFRelease(d);return key;
}
static void verify(CFTypeRef key, CFDataRef sig, const char *filename, Boolean expected) {
    char file[512]; path(file,filename);
    @autoreleasepool {
        NSInputStream *stream=[NSInputStream inputStreamWithFileAtPath:[NSString stringWithUTF8String:file]];
        CHECK(stream);
        CFErrorRef err=NULL;
        CFTypeRef read=SecTransformCreateReadTransformWithReadStream((CFReadStreamRef)stream);
        CFTypeRef hash=SecDigestTransformCreate(kSecDigestSHA1,20,&err);
        CHECK(!err);
        CFTypeRef v=SecVerifyTransformCreate(key,sig,&err);CHECK(!err);
        CFTypeRef g=SecTransformCreateGroupTransform();CHECK(read&&hash&&v&&g);
        CHECK(SecTransformConnectTransforms(read,kSecTransformOutputAttributeName,hash,kSecTransformInputAttributeName,g,&err)==g && !err);
        CHECK(SecTransformConnectTransforms(hash,kSecTransformOutputAttributeName,v,kSecTransformInputAttributeName,g,&err)==g && !err);
        CFTypeRef result=SecTransformExecute(g,&err);
        if(err) fprintf(stderr,"verify error code=%ld\n",(long)CFErrorGetCode(err));
        CHECK(!err && result && CFGetTypeID(result)==CFBooleanGetTypeID());
        CHECK(CFBooleanGetValue(result)==expected);
        CFRelease(result);
        CHECK(!SecTransformExecute(g,&err) && err);
        CFRelease(err); CFRelease(v); CFRelease(hash); CFRelease(read); CFRelease(g);
    }
}
int main(int argc,const char **argv) {
    if(argc==2)dir=argv[1];
    CFTypeRef key=import("public.pem"),wrong=import("wrong.pem");
    CFDataRef sig=data("signature.der");
    verify(key,sig,"payload.bin",true);
    verify(key,sig,"tampered.bin",false);
    verify(wrong,sig,"payload.bin",false);
    CFErrorRef err=NULL;
    const unsigned char invalid[]={0x30,6,2,1,1,2,1,0};
    CFDataRef bad=CFDataCreate(NULL,invalid,sizeof(invalid));
    CHECK(!SecVerifyTransformCreate(key,bad,&err) && err);
    CFRelease(err); CFRelease(bad);
    err=NULL;
    CHECK(!SecDigestTransformCreate(CFSTR("Unknown"),20,&err) && err);
    CFRelease(err);
    CFArrayRef items=NULL;
    CHECK(SecItemImport(sig,NULL,NULL,NULL,0,NULL,NULL,&items)!=0 && !items);
    uint8_t randomness[16];
    CHECK(SecRandomCopyBytes(NULL,sizeof(randomness),randomness)==0);
    CFRelease(sig);CFRelease(wrong);CFRelease(key);
    puts("PD_SECURITY_SPARKLE_DSA_PASS valid accepted; tampered, wrong key and malformed DER rejected; base Security callable");
}
