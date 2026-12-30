/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_COMMON_CT_MEM_H
#define HSM_COMMON_CT_MEM_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Securely wipe a buffer using volatile writes so the compiler cannot elide it. */
void hsm_zeroize(void *ptr, size_t len);

/* Constant-time byte comparison. Returns 0 if equal, non-zero otherwise. */
int hsm_ct_memcmp(const void *lhs, const void *rhs, size_t len);

#ifdef __cplusplus
}
#endif

#endif /* HSM_COMMON_CT_MEM_H */
