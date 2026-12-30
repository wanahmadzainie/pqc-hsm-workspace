/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include "util/ct_mem.h"

void hsm_zeroize(void *ptr, size_t len) {
    volatile uint8_t *bytes = (volatile uint8_t *)ptr;
    size_t i = 0U;

    if (bytes == NULL) {
        return;
    }

    for (i = 0U; i < len; ++i) {
        bytes[i] = 0U;
    }

#if defined(__GNUC__) || defined(__clang__)
    __asm__ __volatile__("" : : "r"(ptr) : "memory");
#endif
}

int hsm_ct_memcmp(const void *lhs, const void *rhs, size_t len) {
    const volatile uint8_t *a = (const volatile uint8_t *)lhs;
    const volatile uint8_t *b = (const volatile uint8_t *)rhs;
    uint8_t diff = 0U;
    size_t i = 0U;

    if (len == 0U) {
        return 0;
    }

    if ((a == NULL) || (b == NULL)) {
        return 1;
    }

    for (i = 0U; i < len; ++i) {
        diff |= (uint8_t)(a[i] ^ b[i]);
    }

    /* Branchless reduction: 0 if diff == 0, 1 if any bit in diff is set. */
    return (int)(((uint32_t)diff | (uint32_t)(0U - (uint32_t)diff)) >> 31U);
}
