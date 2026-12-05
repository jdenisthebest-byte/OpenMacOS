#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>

CFDictionaryRef CoreDisplay_DisplayCreateInfoDictionary(CGDirectDisplayID display) {
    long width = (long)CGDisplayPixelsWide(display);
    long height = (long)CGDisplayPixelsHigh(display);
    if (width <= 0 || height <= 0) return NULL;
    uint32_t vendor = CGDisplayVendorNumber(display), model = CGDisplayModelNumber(display);
    int builtIn = CGDisplayIsBuiltin(display) ? 1 : 0;
    CFStringRef keys[] = { CFSTR("DisplayPixelWidth"), CFSTR("DisplayPixelHeight"),
        CFSTR("DisplayVendorID"), CFSTR("DisplayProductID"), CFSTR("DisplayIsBuiltin") };
    CFNumberRef values[] = { CFNumberCreate(NULL, kCFNumberLongType, &width),
        CFNumberCreate(NULL, kCFNumberLongType, &height), CFNumberCreate(NULL, kCFNumberSInt32Type, &vendor),
        CFNumberCreate(NULL, kCFNumberSInt32Type, &model), CFNumberCreate(NULL, kCFNumberIntType, &builtIn) };
    CFDictionaryRef result = CFDictionaryCreate(NULL, (const void **)keys, (const void **)values,
        sizeof(keys) / sizeof(keys[0]), &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    for (size_t index = 0; index < sizeof(values) / sizeof(values[0]); index++) CFRelease(values[index]);
    return result;
}
