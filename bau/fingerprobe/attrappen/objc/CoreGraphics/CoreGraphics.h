// Attrappe, siehe Foundation.h daneben.
#pragma once
typedef double CGFloat;
typedef struct { CGFloat x, y; } CGPoint;
static inline CGPoint CGPointMake(CGFloat x, CGFloat y) { CGPoint p = {x, y}; return p; }
