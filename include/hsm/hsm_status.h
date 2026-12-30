/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_STATUS_H
#define HSM_STATUS_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
#define HSM_STATIC_ASSERT(cond, msg) static_assert((cond), msg)
extern "C" {
#else
#define HSM_STATIC_ASSERT(cond, msg) _Static_assert((cond), msg)
#endif

typedef uint32_t hsm_status_t;

enum hsm_status_code {
    HSM_OK = 0U,
    HSM_ERR_INVALID_ARG = 1U,
    HSM_ERR_BAD_STATE = 2U,
    HSM_ERR_BUSY = 3U,
    HSM_ERR_AUTH_FAILED = 4U,
    HSM_ERR_POLICY_DENIED = 5U,
    HSM_ERR_KEY_NOT_FOUND = 6U,
    HSM_ERR_NO_MEM = 7U,
    HSM_ERR_CRYPTO_FAIL = 8U,
    HSM_ERR_DMA_FAIL = 9U,
    HSM_ERR_NOT_SUPPORTED = 10U
};

HSM_STATIC_ASSERT(sizeof(hsm_status_t) == 4U, "hsm_status_t must be 4 bytes");

#ifdef __cplusplus
}
#endif

#endif /* HSM_STATUS_H */
