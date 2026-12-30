/* SPDX-License-Identifier: LicenseRef-Proprietary */
#include "hsm/hal_pl_dma.h"
#include "hsm/hsm_abi.h"
#include "hsm/hsm_regmap.h"
#include "hsm/hsm_ring.h"
#include "hsm/hsm_status.h"

uint32_t hsm_abi_version(void) {
    return HSM_ABI_VERSION_CURRENT;
}
