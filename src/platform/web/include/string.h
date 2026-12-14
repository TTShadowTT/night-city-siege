/* string.h for the browser build: slop_web.js supplies these */
#ifndef NCS_WEB_STRING_H
#define NCS_WEB_STRING_H
typedef __SIZE_TYPE__ size_t;
void *memset(void *, int, size_t), *memcpy(void *, const void *, size_t), *memmove(void *, const void *, size_t);
size_t strlen(const char *);
int memcmp(const void *, const void *, size_t), strncmp(const char *, const char *, size_t);
#endif
