#import "PDFormats.h"
#import <Foundation/NSString.h>
#include <stdlib.h>

/* ICU 76 C ABI exposed by the bundled PureDarwin libicui18n. */
typedef struct UNumberFormatter UNumberFormatter;
typedef struct UFormattedNumber UFormattedNumber;
typedef struct UListFormatter UListFormatter;
extern UNumberFormatter *unumf_openForSkeletonAndLocale(const uint16_t *, int32_t, const char *,int32_t *);
extern UFormattedNumber *unumf_openResult(int32_t *);
extern void unumf_formatDouble(const UNumberFormatter *,double,UFormattedNumber *,int32_t *);
extern int32_t unumf_resultToString(const UFormattedNumber *,uint16_t *,int32_t,int32_t *);
extern void unumf_close(UNumberFormatter *);
extern void unumf_closeResult(UFormattedNumber *);
extern UListFormatter *ulistfmt_openForType(const char *,int32_t,int32_t,int32_t *);
extern int32_t ulistfmt_format(const UListFormatter *,const uint16_t *const *,const int32_t *,int32_t,uint16_t *,int32_t,int32_t *);
extern void ulistfmt_close(UListFormatter *);

NSLocale *pd_make_locale(const char *identifier) {
    return [[[NSLocale alloc] initWithLocaleIdentifier:[NSString stringWithUTF8String:identifier]] autorelease];
}
const char *pd_locale_id(void) {
    const char *lang=[[[NSLocale currentLocale] localeIdentifier] UTF8String];
    return lang && *lang ? lang : "en_US";
}
int32_t pd_unit_format(const char *locale,const uint16_t *skeleton,int32_t length,double value,uint16_t *buffer,int32_t capacity) {
    int32_t e=0, n=-1;
    UNumberFormatter *f=unumf_openForSkeletonAndLocale(skeleton,length,locale,&e);
    UFormattedNumber *r=NULL;
    if (e<=0 && f) { r=unumf_openResult(&e); }
    if (e<=0 && r) { unumf_formatDouble(f,value,r,&e); }
    if (e<=0 && r) { n=unumf_resultToString(r,buffer,capacity,&e); }
    if (r) unumf_closeResult(r);
    if (f) unumf_close(f);
    return e>0 || n>=capacity ? -1 : n;
}
int32_t pd_list_format(const char *locale,int32_t width,const uint16_t *flat,const int32_t *lengths,int32_t count,uint16_t *buffer,int32_t capacity) {
    if (count<1 || count>8) return -1;
    const uint16_t *parts[8];
    for (int i=0; i<count; i++) {
        if (lengths[i]<0 || lengths[i]>255) return -1;
        parts[i]=flat; flat+=lengths[i];
    }
    int32_t e=0;
    UListFormatter *f=ulistfmt_openForType(locale,2,width,&e);
    if (e>0 || !f) { if (f) ulistfmt_close(f); return -1; }
    int32_t n=ulistfmt_format(f,parts,lengths,count,buffer,capacity,&e);
    ulistfmt_close(f);
    return e>0 || n>=capacity ? -1 : n;
}
void pd_random_bytes(void *bytes,size_t size) { arc4random_buf(bytes,size); }
typedef void *UDateFormat;
extern UDateFormat *udat_open(int32_t,int32_t,const char *,const uint16_t *,int32_t,const uint16_t *,int32_t,int32_t *);
extern int32_t udat_format(const UDateFormat *,double,uint16_t *,int32_t,void *,int32_t *);
extern void udat_close(UDateFormat *);
int32_t pd_date_format(const char *locale,int32_t d,int32_t t,double seconds,uint16_t *buffer,int32_t capacity) {
    int32_t e=0, n=-1;
    UDateFormat *f=udat_open(t,d,locale,NULL,0,NULL,0,&e);
    if (f && e<=0) n=udat_format(f,seconds*1000,buffer,capacity,NULL,&e);
    if (f) udat_close(f);
    return e>0 || n>=capacity ? -1 : n;
}
