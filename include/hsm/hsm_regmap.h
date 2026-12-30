/* SPDX-License-Identifier: LicenseRef-Proprietary */
#ifndef HSM_REGMAP_H
#define HSM_REGMAP_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* PL crypto accelerator MMIO register offsets */
#define HSM_REG_CTRL 0x0000U
#define HSM_REG_STATUS 0x0004U
#define HSM_REG_IRQ_EN 0x0008U
#define HSM_REG_IRQ_STAT 0x000CU
#define HSM_REG_DMA_DESC_LO 0x0010U
#define HSM_REG_DMA_DESC_HI 0x0014U
#define HSM_REG_VERSION 0x00FCU

/* HSM_REG_CTRL bitfields */
#define HSM_CTRL_START (1U << 0U)
#define HSM_CTRL_RESET (1U << 1U)
#define HSM_CTRL_ZEROIZE (1U << 2U)
#define HSM_CTRL_DMA_EN (1U << 3U)

/* HSM_REG_STATUS bitfields */
#define HSM_STATUS_READY (1U << 0U)
#define HSM_STATUS_BUSY (1U << 1U)
#define HSM_STATUS_ERROR (1U << 2U)
#define HSM_STATUS_TRNG_HEALTH_OK (1U << 3U)

/* HSM_REG_IRQ_EN / HSM_REG_IRQ_STAT bitfields */
#define HSM_IRQ_DMA_DONE (1U << 0U)
#define HSM_IRQ_CRYPTO_DONE (1U << 1U)
#define HSM_IRQ_ERROR (1U << 2U)
#define HSM_IRQ_ALL (HSM_IRQ_DMA_DONE | HSM_IRQ_CRYPTO_DONE | HSM_IRQ_ERROR)

/* HSM_REG_VERSION bitfields: [31:16] major, [15:0] minor */
#define HSM_VERSION_MAJOR_SHIFT 16U
#define HSM_VERSION_MAJOR_MASK 0xFFFF0000U
#define HSM_VERSION_MINOR_MASK 0x0000FFFFU

#ifdef __cplusplus
}
#endif

#endif /* HSM_REGMAP_H */
