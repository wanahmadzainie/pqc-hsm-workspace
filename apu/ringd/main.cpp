/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include <cstdint>
#include <iostream>

#include "hsm/hsm_abi.h"
#include "util/ct_mem.h"

int main() {
    const uint32_t version = hsm_abi_version();
    uint8_t scratch[16] = {};
    hsm_zeroize(scratch, sizeof(scratch));

    std::cout << "hsm_ringd_smoke abi=0x" << std::hex << version << std::dec << '\n';
    return (version == HSM_ABI_VERSION_CURRENT) ? 0 : 1;
}
