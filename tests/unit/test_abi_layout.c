/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

#include "hsm/hal_pl_dma.h"
#include "hsm/hsm_abi.h"
#include "hsm/hsm_regmap.h"
#include "hsm/hsm_ring.h"
#include "hsm/hsm_status.h"
#include "util/ct_mem.h"

static int check_cond(int cond, const char *desc) {
    if (!cond) {
        (void)fprintf(stderr, "FAIL [C11]: %s\n", desc);
        return 1;
    }
    return 0;
}

int main(void) {
    int failures = 0;
    uint8_t buf_a[16] = {1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U, 12U, 13U, 14U, 15U, 16U};
    uint8_t buf_b[16] = {1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U, 11U, 12U, 13U, 14U, 15U, 16U};
    uint8_t zero_buf[16] = {0U};

    /* hsm_status_t */
    failures += check_cond(sizeof(hsm_status_t) == 4U, "sizeof(hsm_status_t) == 4");

    /* hsm_req_hdr_t */
    failures += check_cond(sizeof(hsm_req_hdr_t) == 32U, "sizeof(hsm_req_hdr_t) == 32");
    failures += check_cond(offsetof(hsm_req_hdr_t, abi_version) == 0U, "req.abi_version == 0");
    failures += check_cond(offsetof(hsm_req_hdr_t, opcode) == 4U, "req.opcode == 4");
    failures += check_cond(offsetof(hsm_req_hdr_t, flags) == 6U, "req.flags == 6");
    failures += check_cond(offsetof(hsm_req_hdr_t, seq_id) == 8U, "req.seq_id == 8");
    failures += check_cond(offsetof(hsm_req_hdr_t, session_id) == 12U, "req.session_id == 12");
    failures += check_cond(offsetof(hsm_req_hdr_t, payload_len) == 16U, "req.payload_len == 16");
    failures += check_cond(offsetof(hsm_req_hdr_t, reserved0) == 20U, "req.reserved0 == 20");
    failures += check_cond(offsetof(hsm_req_hdr_t, payload_addr) == 24U, "req.payload_addr == 24");

    /* hsm_resp_hdr_t */
    failures += check_cond(sizeof(hsm_resp_hdr_t) == 32U, "sizeof(hsm_resp_hdr_t) == 32");
    failures += check_cond(offsetof(hsm_resp_hdr_t, abi_version) == 0U, "resp.abi_version == 0");
    failures += check_cond(offsetof(hsm_resp_hdr_t, opcode) == 4U, "resp.opcode == 4");
    failures += check_cond(offsetof(hsm_resp_hdr_t, flags) == 6U, "resp.flags == 6");
    failures += check_cond(offsetof(hsm_resp_hdr_t, seq_id) == 8U, "resp.seq_id == 8");
    failures += check_cond(offsetof(hsm_resp_hdr_t, status) == 12U, "resp.status == 12");
    failures += check_cond(offsetof(hsm_resp_hdr_t, payload_len) == 16U, "resp.payload_len == 16");
    failures += check_cond(offsetof(hsm_resp_hdr_t, reserved0) == 20U, "resp.reserved0 == 20");
    failures += check_cond(offsetof(hsm_resp_hdr_t, reserved1) == 24U, "resp.reserved1 == 24");

    /* hsm_ring_ctrl_t & hsm_ring_slot_hdr_t */
    failures += check_cond(sizeof(hsm_ring_ctrl_t) == 64U, "sizeof(hsm_ring_ctrl_t) == 64");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, magic) == 0U, "ring_ctrl.magic == 0");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, version) == 4U, "ring_ctrl.version == 4");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, head) == 8U, "ring_ctrl.head == 8");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, tail) == 12U, "ring_ctrl.tail == 12");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, capacity) == 16U, "ring_ctrl.capacity == 16");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, slot_size) == 20U,
                           "ring_ctrl.slot_size == 20");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, flags) == 24U, "ring_ctrl.flags == 24");
    failures += check_cond(offsetof(hsm_ring_ctrl_t, reserved) == 28U, "ring_ctrl.reserved == 28");

    failures += check_cond(sizeof(hsm_ring_slot_hdr_t) == 16U, "sizeof(hsm_ring_slot_hdr_t) == 16");
    failures += check_cond(offsetof(hsm_ring_slot_hdr_t, seq_id) == 0U, "ring_slot.seq_id == 0");
    failures += check_cond(offsetof(hsm_ring_slot_hdr_t, length) == 4U, "ring_slot.length == 4");
    failures += check_cond(offsetof(hsm_ring_slot_hdr_t, flags) == 8U, "ring_slot.flags == 8");
    failures += check_cond(offsetof(hsm_ring_slot_hdr_t, reserved) == 12U,
                           "ring_slot.reserved == 12");

    /* hal_pl_dma_desc_t */
    failures += check_cond(sizeof(hal_pl_dma_desc_t) == 32U, "sizeof(hal_pl_dma_desc_t) == 32");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, src_addr) == 0U, "dma.src_addr == 0");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, dst_addr) == 8U, "dma.dst_addr == 8");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, length) == 16U, "dma.length == 16");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, ctrl_flags) == 20U, "dma.ctrl_flags == 20");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, status_flags) == 22U,
                           "dma.status_flags == 22");
    failures += check_cond(offsetof(hal_pl_dma_desc_t, next_desc) == 24U, "dma.next_desc == 24");

    /* Constants & ABI version */
    failures += check_cond(HSM_RING_MAGIC == 0x48534D52U, "HSM_RING_MAGIC == 0x48534D52");
    failures += check_cond(HSM_REG_VERSION == 0x00FCU, "HSM_REG_VERSION == 0x00FC");
    failures += check_cond(HSM_ABI_VERSION_MAJOR == 1U, "HSM_ABI_VERSION_MAJOR == 1");
    failures += check_cond(HSM_ABI_VERSION_MINOR == 0U, "HSM_ABI_VERSION_MINOR == 0");
    failures += check_cond(HSM_ABI_VERSION_CURRENT == 0x00010000U,
                           "HSM_ABI_VERSION_CURRENT == 0x00010000");
    failures += check_cond(hsm_abi_version() == 0x00010000U, "hsm_abi_version() == 0x00010000");

    /* Constant-time comparison & zeroization edge cases */
    failures += check_cond(hsm_ct_memcmp(buf_a, buf_b, sizeof(buf_a)) == 0,
                           "hsm_ct_memcmp equal buffers");
    buf_b[0] ^= 0x80U;
    failures += check_cond(hsm_ct_memcmp(buf_a, buf_b, sizeof(buf_a)) != 0,
                           "hsm_ct_memcmp differing first byte");
    buf_b[0] ^= 0x80U;
    buf_b[15] ^= 0x01U;
    failures += check_cond(hsm_ct_memcmp(buf_a, buf_b, sizeof(buf_a)) != 0,
                           "hsm_ct_memcmp differing last byte");
    failures += check_cond(hsm_ct_memcmp(buf_a, NULL, sizeof(buf_a)) != 0,
                           "hsm_ct_memcmp rhs NULL rejected");
    failures += check_cond(hsm_ct_memcmp(NULL, buf_a, sizeof(buf_a)) != 0,
                           "hsm_ct_memcmp lhs NULL rejected");
    failures += check_cond(hsm_ct_memcmp(NULL, NULL, 0U) == 0, "hsm_ct_memcmp zero length");

    hsm_zeroize(NULL, 16U);
    hsm_zeroize(buf_a, 0U);
    failures += check_cond(buf_a[0] == 1U, "hsm_zeroize zero-length leaves buffer intact");
    hsm_zeroize(buf_a, sizeof(buf_a));
    failures += check_cond(hsm_ct_memcmp(buf_a, zero_buf, sizeof(buf_a)) == 0,
                           "hsm_zeroize clears buffer");

    return (failures == 0) ? 0 : 1;
}
