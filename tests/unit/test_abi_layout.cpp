/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include <array>
#include <cstddef>
#include <cstdint>
#include <iostream>

#include "hsm/hal_pl_dma.h"
#include "hsm/hsm_abi.h"
#include "hsm/hsm_regmap.h"
#include "hsm/hsm_ring.h"
#include "hsm/hsm_status.h"
#include "util/ct_mem.h"

namespace {

int check_cond(bool cond, const char *desc) {
    if (!cond) {
        std::cerr << "FAIL [C++]: " << desc << '\n';
        return 1;
    }
    return 0;
}

} // namespace

int main() {
    int failures = 0;

    static_assert(sizeof(hsm_status_t) == 4U, "hsm_status_t size mismatch in C++");

    static_assert(sizeof(hsm_req_hdr_t) == 32U, "hsm_req_hdr_t size mismatch in C++");
    static_assert(offsetof(hsm_req_hdr_t, abi_version) == 0U, "req.abi_version offset");
    static_assert(offsetof(hsm_req_hdr_t, opcode) == 4U, "req.opcode offset");
    static_assert(offsetof(hsm_req_hdr_t, flags) == 6U, "req.flags offset");
    static_assert(offsetof(hsm_req_hdr_t, seq_id) == 8U, "req.seq_id offset");
    static_assert(offsetof(hsm_req_hdr_t, session_id) == 12U, "req.session_id offset");
    static_assert(offsetof(hsm_req_hdr_t, payload_len) == 16U, "req.payload_len offset");
    static_assert(offsetof(hsm_req_hdr_t, reserved0) == 20U, "req.reserved0 offset");
    static_assert(offsetof(hsm_req_hdr_t, payload_addr) == 24U, "req.payload_addr offset");

    static_assert(sizeof(hsm_resp_hdr_t) == 32U, "hsm_resp_hdr_t size mismatch in C++");
    static_assert(offsetof(hsm_resp_hdr_t, abi_version) == 0U, "resp.abi_version offset");
    static_assert(offsetof(hsm_resp_hdr_t, opcode) == 4U, "resp.opcode offset");
    static_assert(offsetof(hsm_resp_hdr_t, flags) == 6U, "resp.flags offset");
    static_assert(offsetof(hsm_resp_hdr_t, seq_id) == 8U, "resp.seq_id offset");
    static_assert(offsetof(hsm_resp_hdr_t, status) == 12U, "resp.status offset");
    static_assert(offsetof(hsm_resp_hdr_t, payload_len) == 16U, "resp.payload_len offset");
    static_assert(offsetof(hsm_resp_hdr_t, reserved0) == 20U, "resp.reserved0 offset");
    static_assert(offsetof(hsm_resp_hdr_t, reserved1) == 24U, "resp.reserved1 offset");

    static_assert(sizeof(hsm_ring_ctrl_t) == 64U, "hsm_ring_ctrl_t size mismatch in C++");
    static_assert(offsetof(hsm_ring_ctrl_t, magic) == 0U, "ring_ctrl.magic offset");
    static_assert(offsetof(hsm_ring_ctrl_t, version) == 4U, "ring_ctrl.version offset");
    static_assert(offsetof(hsm_ring_ctrl_t, head) == 8U, "ring_ctrl.head offset");
    static_assert(offsetof(hsm_ring_ctrl_t, tail) == 12U, "ring_ctrl.tail offset");
    static_assert(offsetof(hsm_ring_ctrl_t, capacity) == 16U, "ring_ctrl.capacity offset");
    static_assert(offsetof(hsm_ring_ctrl_t, slot_size) == 20U, "ring_ctrl.slot_size offset");
    static_assert(offsetof(hsm_ring_ctrl_t, flags) == 24U, "ring_ctrl.flags offset");
    static_assert(offsetof(hsm_ring_ctrl_t, reserved) == 28U, "ring_ctrl.reserved offset");

    static_assert(sizeof(hsm_ring_slot_hdr_t) == 16U, "hsm_ring_slot_hdr_t size mismatch in C++");
    static_assert(offsetof(hsm_ring_slot_hdr_t, seq_id) == 0U, "ring_slot.seq_id offset");
    static_assert(offsetof(hsm_ring_slot_hdr_t, length) == 4U, "ring_slot.length offset");
    static_assert(offsetof(hsm_ring_slot_hdr_t, flags) == 8U, "ring_slot.flags offset");
    static_assert(offsetof(hsm_ring_slot_hdr_t, reserved) == 12U, "ring_slot.reserved offset");

    static_assert(sizeof(hal_pl_dma_desc_t) == 32U, "hal_pl_dma_desc_t size mismatch in C++");
    static_assert(offsetof(hal_pl_dma_desc_t, src_addr) == 0U, "dma.src_addr offset");
    static_assert(offsetof(hal_pl_dma_desc_t, dst_addr) == 8U, "dma.dst_addr offset");
    static_assert(offsetof(hal_pl_dma_desc_t, length) == 16U, "dma.length offset");
    static_assert(offsetof(hal_pl_dma_desc_t, ctrl_flags) == 20U, "dma.ctrl_flags offset");
    static_assert(offsetof(hal_pl_dma_desc_t, status_flags) == 22U, "dma.status_flags offset");
    static_assert(offsetof(hal_pl_dma_desc_t, next_desc) == 24U, "dma.next_desc offset");

    static_assert(HSM_ABI_VERSION_MAJOR == 1U, "HSM_ABI_VERSION_MAJOR must be 1");
    static_assert(HSM_ABI_VERSION_MINOR == 0U, "HSM_ABI_VERSION_MINOR must be 0");
    static_assert(HSM_ABI_VERSION_CURRENT == 0x00010000U,
                  "HSM_ABI_VERSION_CURRENT must be 0x00010000");

    failures += check_cond(HSM_RING_MAGIC == 0x48534D52U, "HSM_RING_MAGIC matches");
    failures += check_cond(HSM_REG_VERSION == 0x00FCU, "HSM_REG_VERSION matches");
    failures += check_cond(hsm_abi_version() == 0x00010000U,
                           "extern C hsm_abi_version() == 0x00010000");

    std::array<uint8_t, 16> lhs = {0x10U, 0x20U, 0x30U, 0x40U, 0x50U, 0x60U, 0x70U, 0x80U,
                                   0x90U, 0xA0U, 0xB0U, 0xC0U, 0xD0U, 0xE0U, 0xF0U, 0xFFU};
    std::array<uint8_t, 16> rhs = lhs;
    const std::array<uint8_t, 16> zeros = {};

    failures += check_cond(hsm_ct_memcmp(lhs.data(), rhs.data(), lhs.size()) == 0,
                           "extern C hsm_ct_memcmp equal");
    rhs[0] ^= 0x80U;
    failures += check_cond(hsm_ct_memcmp(lhs.data(), rhs.data(), lhs.size()) != 0,
                           "extern C hsm_ct_memcmp differing first byte");
    rhs[0] ^= 0x80U;
    rhs[15] ^= 0x01U;
    failures += check_cond(hsm_ct_memcmp(lhs.data(), rhs.data(), lhs.size()) != 0,
                           "extern C hsm_ct_memcmp differing last byte");
    failures += check_cond(hsm_ct_memcmp(lhs.data(), nullptr, lhs.size()) != 0,
                           "extern C hsm_ct_memcmp rhs nullptr rejected");
    failures += check_cond(hsm_ct_memcmp(nullptr, lhs.data(), lhs.size()) != 0,
                           "extern C hsm_ct_memcmp lhs nullptr rejected");
    failures += check_cond(hsm_ct_memcmp(nullptr, nullptr, 0U) == 0,
                           "extern C hsm_ct_memcmp zero length");

    hsm_zeroize(nullptr, 16U);
    hsm_zeroize(lhs.data(), 0U);
    failures += check_cond(lhs[0] == 0x10U, "extern C hsm_zeroize zero-length leaves buffer");
    hsm_zeroize(lhs.data(), lhs.size());
    failures += check_cond(hsm_ct_memcmp(lhs.data(), zeros.data(), lhs.size()) == 0,
                           "extern C hsm_zeroize clears buffer");

    return (failures == 0) ? 0 : 1;
}
