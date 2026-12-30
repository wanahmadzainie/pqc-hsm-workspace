/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_RING_H
#define HSM_RING_H

#include <stddef.h>
#include <stdint.h>

#include "hsm/hsm_status.h"

#ifdef __cplusplus
extern "C" {
#endif

#define HSM_RING_MAGIC 0x48534D52U
#define HSM_RING_CACHELINE_BYTES 64U

#define HSM_RING_FLAG_READY (1U << 0U)
#define HSM_RING_FLAG_OVERFLOW (1U << 1U)
#define HSM_RING_FLAG_DOORBELL_PENDING (1U << 2U)

#define HSM_RING_SLOT_FLAG_VALID (1U << 0U)
#define HSM_RING_SLOT_FLAG_RESPONSE (1U << 1U)

typedef struct hsm_ring_ctrl {
    uint32_t magic;
    uint32_t version;
    uint32_t head;
    uint32_t tail;
    uint32_t capacity;
    uint32_t slot_size;
    uint32_t flags;
    uint32_t reserved[9];
} hsm_ring_ctrl_t;

typedef struct hsm_ring_slot_hdr {
    uint32_t seq_id;
    uint32_t length;
    uint32_t flags;
    uint32_t reserved;
} hsm_ring_slot_hdr_t;

HSM_STATIC_ASSERT(sizeof(hsm_ring_ctrl_t) == HSM_RING_CACHELINE_BYTES,
                  "hsm_ring_ctrl_t must match 64-byte cache line");
HSM_STATIC_ASSERT(offsetof(hsm_ring_ctrl_t, head) == 8U, "hsm_ring_ctrl_t.head offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_ctrl_t, tail) == 12U, "hsm_ring_ctrl_t.tail offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_ctrl_t, capacity) == 16U, "hsm_ring_ctrl_t.capacity offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_ctrl_t, slot_size) == 20U, "hsm_ring_ctrl_t.slot_size offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_ctrl_t, flags) == 24U, "hsm_ring_ctrl_t.flags offset");

HSM_STATIC_ASSERT(sizeof(hsm_ring_slot_hdr_t) == 16U, "hsm_ring_slot_hdr_t must be 16 bytes");
HSM_STATIC_ASSERT(offsetof(hsm_ring_slot_hdr_t, length) == 4U, "hsm_ring_slot_hdr_t.length offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_slot_hdr_t, flags) == 8U, "hsm_ring_slot_hdr_t.flags offset");
HSM_STATIC_ASSERT(offsetof(hsm_ring_slot_hdr_t, reserved) == 12U,
                  "hsm_ring_slot_hdr_t.reserved offset");

#ifdef __cplusplus
}
#endif

#endif /* HSM_RING_H */
