#pragma once
#include <CoreFoundation/CFArray.h>
#include <stdint.h>
#include <stddef.h>
int32_t CGSMainConnectionID(void);
uintptr_t CGSDefaultConnectionForThread(void);
size_t CGSGetActiveSpace(int32_t connection);
uint32_t CGSSpaceGetType(int32_t connection,size_t space);
CFArrayRef CGSCopySpacesForWindows(int32_t connection,uint32_t mask,CFArrayRef ids);
int32_t CGSSetWindowBackgroundBlurRadius(uintptr_t connection,size_t window,int32_t blur);
