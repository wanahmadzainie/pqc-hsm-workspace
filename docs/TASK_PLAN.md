# Post-Quantum Cryptography Hardware Security Module — Tasks Plan

**Platform:** AMD Zynq UltraScale+ MPSoC (`ZCU106`)  
**Scope:** Locked to [hsm_pqc_sw_architecture.txt](hsm_pqc_sw_architecture.txt) & [references/Functional_Requirements.csv](references/Functional_Requirements.csv) (`REQ-01`..`REQ-24` active; `REQ-25`..`REQ-35` `0 - Deferred`)  
**Primary Offload Target:** Offload `ML-KEM` (`FIPS 203`) and `ML-DSA` (`FIPS 204`) to FPGA Programmable Logic (`PL`) during Months 4–6, replacing `PQ Code Package` behind `crypto_hal.h`  

Previous baselines archived under [archive/](archive/) (`TASK_PLAN_20261215.md`, `TASK_PLAN_20261216_1726.md`).

---

## 1. Architecture & Deliverable Artifacts

- **Canonical ASCII Architecture:** [hsm_pqc_sw_architecture.txt](hsm_pqc_sw_architecture.txt)
- **Software Architecture Overview (1-Page A4 Vector Diagram, No `REQ-XX`, No Milestones):** [hsm_pqc_sw_architecture_overview.pdf](hsm_pqc_sw_architecture_overview.pdf) | [hsm_pqc_sw_architecture_overview.svg](hsm_pqc_sw_architecture_overview.svg)
- **Software Architecture Detailed (2-Page A4 Vector Diagram with `REQ-01..35`, No Milestones):** [hsm_pqc_sw_architecture_detailed.pdf](hsm_pqc_sw_architecture_detailed.pdf) | [Page 1 SVG](hsm_pqc_sw_architecture_detailed_page1.svg) | [Page 2 SVG](hsm_pqc_sw_architecture_detailed_page2.svg)
- **Software Architecture & Design Spec:** [HSM_PQC_SADS.md](HSM_PQC_SADS.md)
- **Excel Task & Traceability Workbook:** [hsm_pqc_task_roadmap.xlsx](hsm_pqc_task_roadmap.xlsx) (`5-Engineer Roadmap` + `REQ-01..35 Traceability`)

---

## 2. Team Structure & Subsystem Ownership

| ID | Role | Locked Subsystem Ownership |
| :--- | :--- | :--- |
| **`LL-1`** | Low-Level SW Engineer 1 | `crypto_hal.h`, **Classical SW** (`Mbed TLS 3.6 LTS`: `AES-128/192/256`, `3DES`, `AES-KW/KWP`, `RSA-OAEP/PSS/PKCS#1` [`CSU` raw modexp optional], `SW ECC P-256/P-384 & ECIES`, `SHA-2/HMAC`; `monocypher-ed25519` RFC 8032), **Pre-Offload SW PQC** (`PQ Code Package`: `mlkem-native`, `mldsa-native`, `Keccak`), **Enclave Key Store & DRBG** (`256 KB` Lockstep `TCM` + `256 KB` `OCM` secret pinning — **zero plaintext keys/TLS buffers in DDR**; `SP 800-108 KMAC/HKDF` `2`-partition `KEK_p[2]`; `RPU0 QSPI` epoch/salt/versioned blob store; `(Part_ID \|\| QSPI_Epoch \|\| Handle)` AAD; peer-auth `HSM-to-HSM Wrap` [`ML-KEM-1024 + KDF + AES-KWP`]; `CTR_DRBG` in `OCM`; crypto-erase & `ACVP` HW/SW parity) |
| **`LL-2`** | Low-Level SW Engineer 2 | **Cortex-A53 Linux Untrusted Relay** (`GEM3` raw TLS socket relay — **no A53 TLS/gRPC/nginx termination**; stripped Linux DT with **no AES/eFUSE/PUF/remoteproc/PCAP drivers**; **`libmetal UIO` shared-memory ring + `IPI1`** [`Conn-ID` mux, `8–16 KiB` zero-copy non-cacheable slots]; `MBK-Wrapped` SD backup & `Syslog-TLS` proxy), **PS Hardware Firewalls** (`DDR_XMPU0..5`, dedicated **`OCM_XMPU`** + TF-A `BL31` relocated to `ZYNQMP_ATF_MEM_BASE`, **`LPD_XPPU`** locking `QSPI`/`Battery RTC`/`IPI1`/`TTC3`/`UART1`, **`PMUFW/XilPM`** EEMI deny rules), **Boot RoT & Flash Split** (`SD/eMMC` Linux vs `RPU0` `QSPI`, `CSU Boot ROM` + `RSA-4096 FSBL` + `ML-DSA-87` + `CSU` tamper/`SYSMON`), **PS/PL Drivers** (**`XilSecure / XilSKey`**, `RPU0 QSPI` & `Battery RTC`, `PL MMIO & BRAM AXI-DMA`) |
| **`RTOS`** | FreeRTOS Engineer | **Cortex-R5F0 Lockstep FreeRTOS Enclave** (`256 KB` `TCM` + `256 KB` `OCM`): **`libmetal UIO` `Copy-Before-Validate`** RX handler + Fixed-ABI mux, **Module State Machine** (`Init -> POST/KAT -> Op/Quorum -> Err/Zeroize`), **`Mbed TLS 3.6` + custom `0x11ED` (`SecP384r1MLKEM1024`) hybrid patch** (`ECDSA P-384` peer certs, `4 KiB` max frag in `OCM`, capped sessions), **Policy/Provisioning/Quorum** (`RBAC` 3 roles, `Shamir M-of-N` quorum, `PIV/PIN` challenge-response, provisioning ceremony, quorum-gated `A/B` FW update, `MBK` backup/peer-auth restore, `PWCT` gate, `CKA_EXTRACTABLE`), **`Battery RTC + QSPI Seq` Hash Audit (`ML-DSA-65` checkpoints; `TTC3` per-boot only)** |
| **`FPGA`** | FPGA Engineer | **Programmable Logic (`PL`) PQC, TRNG & Crypto Engine**: **`XMPU_PL`** (`XAPP1353`, `SMID == RPU0` | Block A53), PL-local `BRAM` + `AXI-DMA` (`hal_pl_dma.h`, zero PS DDR writes), **`[Must]`** `RO-TRNG` + hardware `SP 800-90B RCT/APT`, shared `Keccak-f[1600]` & `Dual-Mod NTT/INTT`, `ML-KEM` & `ML-DSA` (verify first, then sign), **`[Should]`** `AES-GCM` & `SHA-2` (CSU/SW fallback), **`[Optional]`** `ECC P-256/P-384` RTL |
| **`SW`** | Software Engineer | **Host PC / Admin Workstation (Trusted Ceremony Path):** Custom **`libhsm_pkcs11.so`** (`PKCS#11 v3.2`) + `pkcs11-provider` `[OSS]`, **`hsm-agent`** (TLS connection pool, `4 KiB` max frag) -> `libhsm_rpc` (`SecP384r1MLKEM1024 [0x11ED]` + `ECDSA P-384` certs), layered **`Windows CNG KSP`** & **`Java JCE/SunP11`** (risk-sequenced in M3–6 after native PKCS#11 + demos), `luxsh` CLI, `PC/SC` (`pcsc-lite/ccid`) PIV SecMsg / Trusted PC + CI soft token MFA, Shamir `M-of-N` smart-card UI (`MBK-Wrapped` backups), `OpenSSL 3.5` CA, host `nginx + OpenSSL 3.5` TLS offload, firmware code signer, `pyHanko` PDF signer, SIEM `Syslog-TLS` collector |

---

## 3. Phased Execution Schedule (`Months 1–6`)

### Months 1–2 — Rapid Prototyping (`QEMU ZCU106` + Parallel Vivado RTL Simulation)

```mermaid
flowchart LR
    LL2["LL-2: QEMU A53/R5F0 + libmetal UIO Ring + hal_pl_dma.h ABI"] --> RTOS["RTOS: FreeRTOS FSM + MbedTLS 0x11ED + Copy-B4-Validate + QSPI Sim"]
    LL1["LL-1: crypto_hal.h + MbedTLS 3.6 + Monocypher + PQ Code Pkg + OCM/TCM Vault"] --> RTOS
    RTOS --> SW["SW: libhsm_pkcs11.so + hsm-agent + luxsh + PC/SC + Host Demos (QEMU)"]
    FPGA["FPGA: [Must] RO-TRNG, Keccak, NTT + XMPU_PL + BRAM DMA RTL Sim"] -.->|"Freeze hal_pl_dma.h"| LL2
```

- **`LL-1`:** Implement `crypto_hal.h` dispatching Classical SW (`Mbed TLS 3.6`: `AES-128/192/256`, `3DES`, `AES-KW/KWP`, `RSA-OAEP/PSS/PKCS#1`, `SW ECC P-256/P-384 & ECIES`, `SHA-2/HMAC`; `monocypher-ed25519`) and Pre-Offload SW PQC (`mlkem-native`, `mldsa-native`, `Keccak`). Build `TCM`/`OCM`-pinned `key_store` (`SP 800-108 KMAC/HKDF` `KEK_p[2]`, versioned blob headers, `(Part_ID || QSPI_Epoch || Handle)` AAD, `QEMU` virtual QSPI flash driver, peer-auth `ML-KEM-1024 + KDF + AES-KWP` HSM-to-HSM wrap), `CTR_DRBG` (`OCM`) + health tests, `PWCT` helpers, and slot zeroize / crypto-erase (`REQ-01`..`07`, `13`, `14`, `16`).
- **`LL-2`:** Bring up `QEMU ZCU106` (`A53` Non-Secure Linux + lockstep `R5F0`), `GEM3` SLIRP/TAP `Raw TLS Socket Relay` (no A53 TLS/gRPC/nginx), and **unified non-cacheable `libmetal UIO` shared-memory ring (`8–16 KiB` slots, `Conn-ID` mux, `IPI1`; no `remoteproc`, no `16 B` chunking)**. Strip Linux DT (`AES/eFUSE/PUF/remoteproc/PCAP`), relocate TF-A `BL31` to `ZYNQMP_ATF_MEM_BASE`, draft `DDR_XMPU0..5` / `OCM_XMPU` / `LPD_XPPU` linker map, and co-freeze `hal_pl_dma.h` with `FPGA` (`REQ-02`, `07`, `08`, `18`).
- **`RTOS`:** Build FreeRTOS lockstep `R5F0` enclave (`256 KB TCM + 256 KB OCM`): `libmetal UIO` **`Copy-Before-Validate`** RX task, Fixed-ABI mux, **Module State Machine (`Init -> POST/KAT -> Op/Quorum -> Err/Zeroize`)**, custom **`Mbed TLS 3.6` hybrid `SecP384r1MLKEM1024 [0x11ED]` patch** (`mlkem-native` + `ECDSA P-384` peer certs + `4 KiB` OCM buffers + capped sessions), `RBAC` (3 roles), `Shamir M-of-N`, `PIV/PIN` challenge-response, provisioning + `A/B` FW update state handlers, `MBK` backup/restore, `PWCT` gate, `CKA_EXTRACTABLE=FALSE`, and hash-chained `ML-DSA-65` audit log (`REQ-01`, `10`–`12`, `14`, `15`, `18`, `19`, `22`).
- **`FPGA`:** Freeze `hal_pl_dma.h` with `LL-2`; simulate RTL in Vivado (`+` optional early Verilator/Remote-Port co-sim hookup): **`[Must]`** `RO-TRNG` + hardware `SP 800-90B RCT/APT`, shared `Keccak-f[1600]`, `Dual-Mod NTT/INTT`, `XMPU_PL` (`XAPP1353`, `SMID == RPU0`), PL-local `BRAM + AXI-DMA` (`Zero PS DDR writes`), and top-level `ML-KEM`/`ML-DSA` FSMs (`REQ-03`–`05`, `07`, `08`).
- **`SW`:** Build custom **`libhsm_pkcs11.so` (`PKCS#11 v3.2`)** + `pkcs11-provider` `[OSS]` bridge + **`hsm-agent`** (TLS connection pool, `4 KiB` max frag) -> `libhsm_rpc` (`0x11ED` + `ECDSA P-384` peer certs); implement `luxsh` CLI, `PC/SC` (`pcsc-lite/ccid`) `PIV` SecMsg / Trusted Admin PC + CI soft token, Shamir UI (`Shares ONLY on SO Smart Cards`, `MBK-Wrapped` backups); validate `OpenSSL 3.5` CA, host `nginx` offload, firmware code-signing, and `pyHanko` PDF signing on QEMU (`REQ-10`, `12`, `15`, `17`, `19`–`21`, `23`, `24`).

**Month 2 Exit Gate (QEMU):** End-to-end `libhsm_pkcs11.so` -> `hsm-agent` -> `0x11ED` TLS 1.3 (`Copy-Before-Validate` on `libmetal UIO` ring), `2`-partition RBAC/quorum/`QSPI_Epoch`, `Module FSM`, CA/TLS/code/PDF demos passing on `QEMU ZCU106` using `Pre-Offload SW PQC`, plus Vivado RTL simulation green on `RO-TRNG`, `Keccak`, `NTT`, `XMPU_PL`, and `BRAM AXI-DMA`.

---

### Month 3 — `ZCU106` Hardware Bring-Up, Isolation Verification & Baseline Bitstream

- **`LL-1`:** Enforce zero-plaintext-in-DDR audit across `16 MiB` DDR / `256 KB OCM` / `256 KB TCM`, wire `crypto_hal.h` runtime switcher (`Pre-Offload SW PQC` <-> `PL FPGA Offload`), and run bit-exact `ACVP` parity comparisons against early PL cores & optional `XilSecure` `RSA` modexp (`REQ-01`, `02`, `05`).
- **`LL-2`:** Bring up silicon isolation before A53 boots (`FSBL`/`PMUFW`): lock **`DDR_XMPU0..5`**, **`OCM_XMPU`** (`RPU0 + CSU DMA`, `BL31` in DDR), **`LPD_XPPU`** (`QSPI`, `Battery RTC`, `IPI1`, `TTC3`, `UART1`, `HPM_FPD` unmapped), and **`PMUFW/XilPM`** EEMI deny rules + `CSU` tamper/`SYSMON -> BBRAM Zeroize`. Enable `CSU Boot ROM` + `RSA-4096 FSBL` + `ML-DSA-87` FW verify + `A/B` QSPI fallback (`SD/eMMC` Linux boot, dev boards in non-fusing boot-header mode; permanent eFUSEs reserved for final units). Integrate **`XilSecure / XilSKey`** (`PUF Reg`, `eFUSE`, unreadable `BBRAM` 256-bit `DRK`), real `GEM3`, `RPU0 QSPI` & `Battery RTC` drivers, external RNG provisioning, `SD MBK-Wrapped` backup proxy, and `PL MMIO + BRAM AXI-DMA` driver (`REQ-02`, `07`–`09`, `18`, `22`).
- **`RTOS`:** Port FreeRTOS enclave to physical lockstep `RPU0`, integrate real `Battery RTC` + persistent `RPU0 QSPI` audit sequence & key-blob storage (`TTC3` per-boot only), execute initial `Provisioning Ceremony`, tune OCM/TCM watermarks, and run `Copy-Before-Validate` stress tests across uncached `libmetal UIO` slots (`REQ-07`, `09`, `13`, `16`, `18`, `22`).
- **`FPGA`:** Synthesize, place-and-route, and close timing on `ZCU106` for baseline PL bitstream (`XMPU_PL`, `RO-TRNG RCT/APT`, `BRAM AXI-DMA`, `Keccak-f[1600]`, `Dual-Mod NTT/INTT`); run `>= 1,000,000` raw entropy samples for `SP 800-90B` min-entropy assessment (`AC-12`) and verify `A53` blocking + `RPU0` DMA IRQ on silicon (`REQ-05`, `07`, `08`).
- **`SW`:** Re-verify all QEMU tools over `ZCU106` RJ45 LAN (`nginx + OpenSSL 3.5` on Host -> HSM, `OpenSSL CA`, `luxsh`, `pyHanko`); deploy external `SIEM Syslog-TLS` collector; begin scoped **`Windows CNG KSP`** & **`Java JCE/SunP11`** layered strictly on `libhsm_pkcs11.so` (`REQ-17`, `20`–`24`).

**Month 3 Exit Gate (Silicon Bring-Up):** Signed `BOOT.bin` enforces `DDR_XMPU`, `OCM_XMPU`, `LPD_XPPU`, `PMUFW` EEMI locks, and `XMPU_PL` on physical `ZCU106`; `XilSKey` `DRK` unwraps into `OCM`; `RPU0 QSPI` persists epochs/blobs/audit sequences across reboots; baseline `RO-TRNG`/`Keccak`/`NTT` bitstream passes silicon timing and `SP 800-90B` entropy check.

---

### Months 4–6 — Main Deliverable: `FPGA ML-KEM` & `ML-DSA` Offload Replacing `PQ Code Package`

- **`FPGA`:** Integrate full **`[Must]` `ML-KEM`** and **`ML-DSA` (`Verify` first, then `Sign`)** RTL engines onto shared `Keccak-f[1600]` / `Dual-Mod NTT/INTT` cores on `ZCU106`; validate bit-exact `ACVP` vectors over `R5F0 -> BRAM AXI-DMA`; add **`[Should]` `AES-GCM` & `SHA-2`** RTL (or keep `CSU AES + Mbed TLS SHA-2` fallback if timing/area tight) (`REQ-03`–`05`, `08`).
- **`LL-1`:** **Primary Offload Cutover:** Route `ML-KEM` and `ML-DSA` calls in `crypto_hal.h` to `PS/PL AXI-DMA`, **replacing `PQ Code Package` in active PQC operations**. Verify bit-exact `ACVP` parity vs SW baseline (`mlkem-native`/`mldsa-native`), `PWCT`, post-erasure `TCM`/`OCM`/`DDR`/`QSPI` zeroization (`AC-10`), and SW-vs-FPGA speedups (`AC-11`) (`REQ-01`, `03`–`06`, `16`).
- **`LL-2`:** Extend `PL MMIO & BRAM AXI-DMA` driver for pipelined `ML-KEM` / `ML-DSA` descriptors; bring up `A53` `Signed Audit Syslog-TLS Forwarder`; execute negative firewall/EEMI fault-injection suite verifying A53 cannot access enclave DDR, `OCM`, `RPU0 QSPI`, `Battery RTC`, `CSU` keys, or PL engines (`REQ-08`, `22`); burn release eFUSEs (`JTAG Disable` + PK0/rollback) on deliverable units (`AC-18`, `AC-19`).
- **`RTOS`:** Validate `Module FSM` fault-to-`Zeroize` latch, `A/B` quorum-gated FW update rollback drill, concurrency stability under DMA waits, and `ML-DSA-65` hash-chained checkpoint verification (`AC-1`, `AC-15`, `AC-16`) (`REQ-01`, `09`, `19`, `22`).
- **`SW`:** Finalize layered **`Windows CNG KSP`** & **`Java JCE/SunP11`** (`REQ-17`) and run full acceptance showcase against FPGA-offloaded `ZCU106` units: `nginx + OpenSSL 3.5` (`SecP384r1MLKEM1024`/`X25519MLKEM768` + HSM key), Root/Issuing CA, `pyHanko` PDF signing, `ML-DSA` firmware signing, and external `SIEM Syslog-TLS` audit chain verification (`REQ-17`, `20`–`24`).

---

## 4. Explicitly Deferred (`0 - Deferred`, Out of Scope)

Per [references/Functional_Requirements.csv](references/Functional_Requirements.csv), **`REQ-25`..`REQ-35`** (Tamper-Resistant Chassis, Tamper Evidence, Active Tamper Response mesh, FIPS 140-2/140-3 Lab Certification, Automated Key Rotation, HSM Cloning/Sync, High Availability, Custom Code Execution, Payment Processing, IoT Device Identity, Blockchain/Crypto) are deferred with zero tasks scheduled.
