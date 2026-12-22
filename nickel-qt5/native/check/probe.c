#include <stdio.h>
#include <arm_neon.h>
#if __GLIBC__ != 2 || __GLIBC_MINOR__ != 19
#error Wrong glibc headers
#endif
#if !defined(__ARM_PCS_VFP) || !defined(__ARM_NEON) || __ARM_ARCH != 7 || !defined(__thumb2__)
#error Expected ARMv7 Thumb-2 hard float with NEON
#endif
int main(void) { return puts("Kobo") < 0; }
