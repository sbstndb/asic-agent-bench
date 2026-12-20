#include <stddef.h>
void setStats(int active) { *(volatile unsigned *)0x20004 = active; }
void *memcpy(void *dst, const void *src, size_t n) {
  for (size_t i=0; i<n; i++) ((char*)dst)[i] = ((const char*)src)[i];
  return dst;
}
void *memset(void *dst, int value, size_t n) {
  for (size_t i=0; i<n; i++) ((char*)dst)[i] = value;
  return dst;
}
