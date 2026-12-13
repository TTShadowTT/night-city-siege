/* math.h for the browser build: the core is compiled with no C library, and slop_web.js supplies these from Math */
#ifndef NCS_WEB_MATH_H
#define NCS_WEB_MATH_H
float sinf(float), cosf(float), atan2f(float, float), sqrtf(float), floorf(float), roundf(float), fabsf(float);
float fminf(float, float), fmaxf(float, float), fmodf(float, float), powf(float, float), expf(float);
#endif
