/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_HAL_PL_DMA_H
#define HSM_HAL_PL_DMA_H

#include <stddef.h>
#include <stdint.h>

#include "hsm/hsm_status.h"

#ifdef __cplusplus
extern "C" {
#endif

#define HAL_PL_DMA_CTRL_IRQ_ON_DONE (1U << 0U)
#define HAL_PL_DMA_CTRL_LAST (1U << 1U)
#define HAL_PL_DMA_CTRL_ZEROIZE_SRC (1U << 2U)

#define HAL_PL_DMA_STAT_DONE (1U << 0U)
#define HAL_PL_DMA_STAT_ERR_BUS (1U << 1U)
#define HAL_PL_DMA_STAT_ERR_ALIGN (1U << 2U)

typedef struct hal_pl_dma_desc {
    uint64_t src_addr;
    uint64_t dst_addr;
    uint32_t length;
    uint16_t ctrl_flags;
    uint16_t status_flags;
    uint64_t next_desc;
} hal_pl_dma_desc_t;

HSM_STATIC_ASSERT(sizeof(hal_pl_dma_desc_t) == 32U, "hal_pl_dma_desc_t must be 32 bytes");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, src_addr) == 0U, "hal_pl_dma_desc_t.src_addr offset");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, dst_addr) == 8U, "hal_pl_dma_desc_t.dst_addr offset");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, length) == 16U, "hal_pl_dma_desc_t.length offset");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, ctrl_flags) == 20U,
                  "hal_pl_dma_desc_t.ctrl_flags offset");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, status_flags) == 22U,
                  "hal_pl_dma_desc_t.status_flags offset");
HSM_STATIC_ASSERT(offsetof(hal_pl_dma_desc_t, next_desc) == 24U,
                  "hal_pl_dma_desc_t.next_desc offset");

#ifdef __cplusplus
}
#endif

#endif /* HSM_HAL_PL_DMA_H */
