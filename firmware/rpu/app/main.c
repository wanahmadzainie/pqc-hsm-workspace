/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include <stdint.h>

#include "hsm/hsm_abi.h"
#include "util/ct_mem.h"

int main(void) {
    uint8_t scratch[32] = {0xA5U};
    uint32_t abi_ver = hsm_abi_version();

    scratch[0] = (uint8_t)(abi_ver & 0xFFU);
    hsm_zeroize(scratch, sizeof(scratch));

    return (abi_ver == HSM_ABI_VERSION_CURRENT) ? 0 : 1;
}
