#include <CoreGraphics/CGGeometry.h>
// The Foundation ABI stores one CGFloat per edge in this order.
typedef struct { CGFloat top, left, bottom, right; } NSEdgeInsets;
_Static_assert(sizeof(NSEdgeInsets)==4*sizeof(double),"Intel Foundation edge-insets ABI");
const NSEdgeInsets NSEdgeInsetsZero = { 0,0,0,0 };
