/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_ABI_H
#define HSM_ABI_H

#include <stddef.h>
#include <stdint.h>

#include "hsm/hsm_status.h"

#ifdef __cplusplus
extern "C" {
#endif

#define HSM_ABI_VERSION_MAJOR 1U
#define HSM_ABI_VERSION_MINOR 0U
#define HSM_ABI_VERSION_MAKE(maj, min) \
    ((((uint32_t)(maj) & 0xFFFFU) << 16U) | ((uint32_t)(min) & 0xFFFFU))
#define HSM_ABI_VERSION_CURRENT HSM_ABI_VERSION_MAKE(HSM_ABI_VERSION_MAJOR, HSM_ABI_VERSION_MINOR)

HSM_STATIC_ASSERT(HSM_ABI_VERSION_CURRENT == 0x00010000U,
                  "HSM_ABI_VERSION_CURRENT must evaluate to 0x00010000");

typedef uint16_t hsm_opcode_t;

enum hsm_cmd_opcode {
    HSM_CMD_PING = 0x0001U,
    HSM_CMD_GET_INFO = 0x0002U,
    HSM_CMD_SELFTEST = 0x0003U,
    HSM_CMD_KEYGEN = 0x0010U,
    HSM_CMD_SIGN = 0x0011U,
    HSM_CMD_VERIFY = 0x0012U,
    HSM_CMD_KEM_ENCAPS = 0x0020U,
    HSM_CMD_KEM_DECAPS = 0x0021U
};

typedef struct hsm_req_hdr {
    uint32_t abi_version;
    uint16_t opcode;
    uint16_t flags;
    uint32_t seq_id;
    uint32_t session_id;
    uint32_t payload_len;
    uint32_t reserved0;
    uint64_t payload_addr;
} hsm_req_hdr_t;

typedef struct hsm_resp_hdr {
    uint32_t abi_version;
    uint16_t opcode;
    uint16_t flags;
    uint32_t seq_id;
    hsm_status_t status;
    uint32_t payload_len;
    uint32_t reserved0;
    uint64_t reserved1;
} hsm_resp_hdr_t;

HSM_STATIC_ASSERT(sizeof(hsm_req_hdr_t) == 32U, "hsm_req_hdr_t must be 32 bytes");
HSM_STATIC_ASSERT(offsetof(hsm_req_hdr_t, opcode) == 4U, "hsm_req_hdr_t.opcode offset");
HSM_STATIC_ASSERT(offsetof(hsm_req_hdr_t, seq_id) == 8U, "hsm_req_hdr_t.seq_id offset");
HSM_STATIC_ASSERT(offsetof(hsm_req_hdr_t, payload_len) == 16U, "hsm_req_hdr_t.payload_len offset");
HSM_STATIC_ASSERT(offsetof(hsm_req_hdr_t, payload_addr) == 24U,
                  "hsm_req_hdr_t.payload_addr offset");

HSM_STATIC_ASSERT(sizeof(hsm_resp_hdr_t) == 32U, "hsm_resp_hdr_t must be 32 bytes");
HSM_STATIC_ASSERT(offsetof(hsm_resp_hdr_t, opcode) == 4U, "hsm_resp_hdr_t.opcode offset");
HSM_STATIC_ASSERT(offsetof(hsm_resp_hdr_t, status) == 12U, "hsm_resp_hdr_t.status offset");
HSM_STATIC_ASSERT(offsetof(hsm_resp_hdr_t, payload_len) == 16U,
                  "hsm_resp_hdr_t.payload_len offset");
HSM_STATIC_ASSERT(offsetof(hsm_resp_hdr_t, reserved1) == 24U, "hsm_resp_hdr_t.reserved1 offset");

uint32_t hsm_abi_version(void);

#ifdef __cplusplus
}
#endif

#endif /* HSM_ABI_H */
