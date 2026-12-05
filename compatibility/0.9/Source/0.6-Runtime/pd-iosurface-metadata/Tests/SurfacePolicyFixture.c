#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include <stdint.h>
extern CFTypeRef IOSurfaceCreate(CFDictionaryRef);
extern size_t IOSurfaceGetAllocSize(CFTypeRef);
extern void *IOSurfaceGetBaseAddress(CFTypeRef);
extern int IOSurfaceLock(CFTypeRef,uint32_t,uint32_t*);
extern int IOSurfaceUnlock(CFTypeRef,uint32_t,uint32_t*);
extern void IOSurfaceSetValue(CFTypeRef,CFStringRef,CFTypeRef);
extern CFTypeRef IOSurfaceCopyValue(CFTypeRef,CFStringRef);
extern int IOSurfaceSetPurgeable(CFTypeRef,uint32_t,uint32_t*);
extern const CFStringRef kIOSurfaceColorSpace,kIOSurfaceWidth,kIOSurfaceHeight,kIOSurfaceBytesPerElement;

int main(void) {
    int n=32,bpe=4;
    CFNumberRef dim=CFNumberCreate(NULL,kCFNumberIntType,&n);
    CFNumberRef element=CFNumberCreate(NULL,kCFNumberIntType,&bpe);
    const void *keys[]={kIOSurfaceWidth,kIOSurfaceHeight,kIOSurfaceBytesPerElement};
    const void *values[]={dim,dim,element};
    CFDictionaryRef properties=CFDictionaryCreate(NULL,keys,values,3,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    CFTypeRef surface=IOSurfaceCreate(properties);
    CFRelease(properties);CFRelease(element);CFRelease(dim);
    if(!surface || IOSurfaceGetAllocSize(surface)<4096 || !CFEqual(kIOSurfaceColorSpace,CFSTR("IOSurfaceColorSpace"))) return 2;
    const void *cs[]={CFSTR("kCGColorSpaceSRGB")};
    CFArrayRef encoded=CFArrayCreate(NULL,cs,1,&kCFTypeArrayCallBacks);
    IOSurfaceSetValue(surface,kIOSurfaceColorSpace,encoded);
    CFTypeRef returned=IOSurfaceCopyValue(surface,kIOSurfaceColorSpace);
    if(!returned || !CFEqual(returned,encoded)) return 3;
    CFRelease(returned);CFRelease(encoded);
    if(IOSurfaceLock(surface,0,NULL)!=0) return 4;
    uint8_t *pixels=IOSurfaceGetBaseAddress(surface);
    if(!pixels) return 5;
    pixels[0]=0x37;
    pixels[4095]=0xb3;
    if(IOSurfaceUnlock(surface,0,NULL)!=0) return 6;
    uint32_t old=99;
    if(IOSurfaceSetPurgeable(surface,3,&old)!=0 || old!=0 ||
       IOSurfaceSetPurgeable(surface,0,NULL)!=0) return 7;
    if(IOSurfaceSetPurgeable(surface,1,&old)!=(int32_t)0xe00002c7 ||
       IOSurfaceSetPurgeable(surface,2,&old)!=(int32_t)0xe00002c7 ||
       IOSurfaceSetPurgeable(surface,4,&old)!=(int32_t)0xe00002c2) return 8;
    if(IOSurfaceLock(surface,1,NULL)!=0 || pixels[0]!=0x37 || pixels[4095]!=0xb3) return 9;
    if(IOSurfaceUnlock(surface,1,NULL)!=0) return 10;
    CFRelease(surface);
    puts("PD_IOSURFACE_METADATA_PASS color properties retained, native buffer and pixels preserved");
    puts("PD_IOSURFACE_NONVOLATILE_PASS current state queried, destructive transitions rejected");
}
