# PQC HSM Workspace (`Zynq UltraScale+ MPSoC ZCU106`)

Industrial Post-Quantum Cryptography Hardware Security Module (`PQC HSM`) workspace aligned with [docs/HSM_PQC_SADS.md](docs/HSM_PQC_SADS.md), [docs/hsm_pqc_sw_architecture.txt](docs/hsm_pqc_sw_architecture.txt), and [docs/TASK_PLAN.md](docs/TASK_PLAN.md).

## Repository Separation

- **`pqc-hsm-workspace` (This Repo):** Core firmware, boot/firewall policies, PL FPGA RTL, A53 relay, Host PKCS#11/CNG/JCE/CLI/demos, contracts, third-party manifests, verification suites, and compliance docs.
- **`zynqmp-builder-yocto` (Separate Repo #2):** Yocto BSP, hardware isolation DTS/recipes, QEMU harness, and signed WIC image builder (`git@github.com:wanahmadzainie/zynqmp-builder-yocto.git`), gitignored inside `/zynqmp-builder-yocto/`.

## Directory Overview

| Path | Domain / Role |
| :--- | :--- |
| `interfaces/` | Single source of truth: `hsm_abi.h`, `crypto_hal.h`, `hal_pl_dma.h`, shared `mem_map/`, PKCS#11 IDs, PL regmaps |
| `boot/` | **[Crypto Boundary - RoT]** `PMUFW` EEMI deny rules, `FSBL` `XMPU`/`XPPU`, Bootgen `.bif` templates, provisioning |
| `enclave/` | **[Crypto Boundary - Runtime]** `Cortex-R5F0` FreeRTOS enclave, `Mbed TLS 3.6 + 0x11ED`, `PQ Code Pkg` -> `PL` offload, `hw/` vs `qemu_sim/` |
| `fpga/` | **[Crypto Boundary - HW]** `XMPU_PL`, `BRAM AXI-DMA`, `RO-TRNG` (`RCT`/`APT`), `Keccak`, `NTT`, `ML-KEM`, `ML-DSA`, co-sim & `.xsa` manifests |
| `linux/` | **[Untrusted]** `Cortex-A53` `GEM3` raw TLS byte relay, `libmetal UIO` ring proxy, SD backup & `Syslog-TLS` forwarder |
| `client/` | **[Untrusted]** Host `libhsm_rpc`, `hsm-agent`, `libhsm_pkcs11.so`, `luxsh`, `CNG KSP`, `Java JCE`, `OpenSSL 3.5` / `nginx` / `pyHanko` demos |
| `third_party/` | Audited external dependencies (`manifests.lock`), `Mbed TLS 3.6` `0x11ED` patches, `PQ Code Package`, `Monocypher` |
| `tests/` | Cross-ABI `_Static_assert` checks, NIST ACVP/CAVP KATs, fuzzers, negative tamper tests, `AC-1..19` acceptance suites |
| `tools/` | Static analysis configs, `SP 800-90B` entropy evaluation, ELF `W^X`/budget checks, ephemeral dev fixtures, `hooks/` |
| `security/` | Threat model (`STRIDE`), `REQ-01..35` / `AC-1..19` compliance matrix, SBOM templates |
| `docs/` | Canonical SADS, architecture diagrams (`overview` / `detailed`), `TASK_PLAN.md`, roadmap, and normative references |

## Quick Start

```bash
# 1. Enable repository security hooks
git config core.hooksPath tools/hooks

# 2. (Optional, for Yocto / QEMU / WIC builds) Fetch the separate BSP repo + Xilinx layers
./scripts/setup-yocto.sh
```
