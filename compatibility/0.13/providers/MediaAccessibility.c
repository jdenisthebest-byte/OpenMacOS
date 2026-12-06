#include <CoreFoundation/CFPreferences.h>
#include <CoreGraphics/CGColor.h>
#include <CoreText/CTFontDescriptor.h>

const CFStringRef kMACaptionAppearanceSettingsChangedNotification =
    CFSTR("com.apple.mediaaccessibility.captionAppearanceSettingsChanged");

static CFTypeRef setting(CFIndex domain, CFStringRef key)
{
    return domain ? CFPreferencesCopyAppValue(key, CFSTR("org.openmac.captionappearance")) : NULL;
}

static CGFloat number(CFIndex domain, CFIndex *behavior, CFStringRef key,
                      CGFloat fallback, CGFloat max)
{
    CFTypeRef value = setting(domain, key);
    double result;
    Boolean set = value && CFGetTypeID(value) == CFNumberGetTypeID() &&
        CFNumberGetValue((CFNumberRef)value, kCFNumberDoubleType, &result) && result >= 0 && result <= max;
    if (value) CFRelease(value);
    // A user setting takes precedence. Default settings allow the media's own caption style.
    if (behavior) *behavior = set ? 0 : 1;
    return set ? result : fallback;
}

static CGColorRef color(CFIndex domain, CFIndex *behavior, CFStringRef key, CGFloat fallback)
{
    CFTypeRef value = setting(domain, key);
    CGFloat rgba[4] = {fallback, fallback, fallback, 1};
    Boolean set = value && CFGetTypeID(value) == CFArrayGetTypeID() &&
        CFArrayGetCount((CFArrayRef)value) == 3;
    for (CFIndex i = 0; set && i < 3; ++i) {
        CFTypeRef component = CFArrayGetValueAtIndex((CFArrayRef)value, i);
        double channel;
        set = CFGetTypeID(component) == CFNumberGetTypeID() &&
            CFNumberGetValue((CFNumberRef)component, kCFNumberDoubleType, &channel) &&
            channel >= 0 && channel <= 1;
        if (set) rgba[i] = channel;
    }
    if (value) CFRelease(value);
    if (!set) rgba[0] = rgba[1] = rgba[2] = fallback;
    if (behavior) *behavior = set ? 0 : 1;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    if (!space) return NULL;
    CGColorRef result = CGColorCreate(space, rgba);
    CGColorSpaceRelease(space);
    return result;
}

CGColorRef MACaptionAppearanceCopyForegroundColor(CFIndex domain, CFIndex *behavior)
{
    return color(domain, behavior, CFSTR("ForegroundColor"), 1);
}
CGColorRef MACaptionAppearanceCopyBackgroundColor(CFIndex domain, CFIndex *behavior)
{
    return color(domain, behavior, CFSTR("BackgroundColor"), 0);
}
CGColorRef MACaptionAppearanceCopyWindowColor(CFIndex domain, CFIndex *behavior)
{
    return color(domain, behavior, CFSTR("WindowColor"), 0);
}
CGFloat MACaptionAppearanceGetForegroundOpacity(CFIndex domain, CFIndex *behavior)
{
    return number(domain, behavior, CFSTR("ForegroundOpacity"), 1, 1);
}
CGFloat MACaptionAppearanceGetBackgroundOpacity(CFIndex domain, CFIndex *behavior)
{
    return number(domain, behavior, CFSTR("BackgroundOpacity"), 0.75, 1);
}
CGFloat MACaptionAppearanceGetWindowOpacity(CFIndex domain, CFIndex *behavior)
{
    return number(domain, behavior, CFSTR("WindowOpacity"), 0, 1);
}
CGFloat MACaptionAppearanceGetRelativeCharacterSize(CFIndex domain, CFIndex *behavior)
{
    return number(domain, behavior, CFSTR("RelativeCharacterSize"), 1, 2);
}
CGFloat MACaptionAppearanceGetWindowRoundedCornerRadius(CFIndex domain, CFIndex *behavior)
{
    return number(domain, behavior, CFSTR("WindowRoundedCornerRadius"), 0, 100);
}
CFIndex MACaptionAppearanceGetTextEdgeStyle(CFIndex domain, CFIndex *behavior)
{
    return (CFIndex)number(domain, behavior, CFSTR("TextEdgeStyle"), 0, 6);
}
CTFontDescriptorRef MACaptionAppearanceCopyFontDescriptorForStyle(CFIndex domain, CFIndex *behavior,
                                                                 CFIndex style)
{
    CFStringRef font = CFSTR("Helvetica");
    if (style == 1) font = CFSTR("Courier");
    if (style == 2) font = CFSTR("Times New Roman");
    if (style == 3) font = CFSTR("Menlo");
    CFTypeRef value = setting(domain, CFSTR("FontName"));
    Boolean set = value && CFGetTypeID(value) == CFStringGetTypeID();
    CTFontDescriptorRef result = CTFontDescriptorCreateWithNameAndSize(set ? (CFStringRef)value : font, 0);
    if (value) CFRelease(value);
    if (behavior) *behavior = set ? 0 : 1;
    return result;
}
