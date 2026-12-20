# Software Architecture & Design Specification (SADS)
# Post-Quantum Cryptography Hardware Security Module (PQC HSM)

---

## 1. Document Control, Introduction & Acronyms

### 1.1 Document Metadata

| Attribute | Locked Architecture Baseline (Untrusted A53 Relay + Lockstep R5F0 Enclave) |
| :--- | :--- |
| **Document ID** | `LUXYD-RND-HSM-PQC-SADS` (Supersedes `OP-TEE` baseline in [archive/ARCHITECTURE_20261215.md](archive/ARCHITECTURE_20261215.md)) |
| **Document Type** | Software Architecture & Design Specification (SADS) |
| **Updated** | `2026-12-16` (Synced to locked [hsm_pqc_sw_architecture.txt](hsm_pqc_sw_architecture.txt), [hsm_pqc_sw_architecture_overview.pdf](hsm_pqc_sw_architecture_overview.pdf), [hsm_pqc_sw_architecture_detailed.pdf](hsm_pqc_sw_architecture_detailed.pdf)) |
| **Target Platform** | AMD Zynq UltraScale+ MPSoC (`ZCU106` / `XCZU7EV`) |
| **APU Role & OS** | Quad `Cortex-A53` hardened Linux (`GEM3` raw TLS byte relay, `libmetal UIO` IPC relay, `SD` `MBK-Wrapped` backup & `Syslog-TLS` proxy) — **Untrusted Housekeeping Only (DT stripped of AES/eFUSE/PUF/remoteproc/PCAP drivers)** |
| **RPU Role & Enclave** | Lockstep `Cortex-R5F0` FreeRTOS Enclave (`256 KB` combined Lockstep `TCM` + `256 KB` `OCM` secrets/TLS plaintext + `16 MiB` DDR code/ciphertext + `RPU0`-exclusive `QSPI`) — **Sole HSM Security Boundary & Key Custodian** |
| **Primary Host Interfaces** | Rear panel `GEM3` GbE (`No Ext Console / USB`) -> Custom `libhsm_pkcs11.so` (`PKCS#11 v3.2`) + `pkcs11-provider`, layered `Windows CNG KSP` & `Java JCE/SunP11`, `hsm-agent` (TLS pool, `4 KiB` frag), `luxsh` Admin CLI over Mutual-Auth TLS 1.3 (`SecP384r1MLKEM1024 [0x11ED]` + `ECDSA P-384` peer certs) |
| **Normative Sources** | [references/Functional_Requirements.csv](references/Functional_Requirements.csv), [PQC HSM functional architecture.png](references/PQC%20HSM%20functional%20architecture.png), [references/HSM-Requirements-v1.0.pdf](references/HSM-Requirements-v1.0.pdf), [references/HSM_PQC_Prototype_Grant_Proposal_v1.2.pdf](references/HSM_PQC_Prototype_Grant_Proposal_v1.2.pdf) |
| **Status** | Locked Architecture Baseline (`REQ-01`..`REQ-24` active; `REQ-25`..`REQ-35` deferred) |

### 1.2 Purpose, Scope & Architectural Decisions
This SADS defines the locked **Untrusted A53 Network/Backup Relay + Lockstep Cortex-R5F0 FreeRTOS Enclave** architecture:
1. **The RPU0 Lockstep Enclave is the sole runtime HSM security boundary:** Key generation, `DRK` -> `KEK_p[2]` derivation (`SP 800-108 KMAC/HKDF`), `AES-256-GCM` key blob wrapping with `QSPI_Epoch` anti-rollback `AAD`, `RBAC` (`SO`, `Crypto User`, `Auditor`), `PIV/PIN` MFA verification, `Shamir M-of-N` quorum, `ML-DSA-65` hash-chained audit logging (`Battery RTC + QSPI Seq`), `CTR_DRBG(AES-256)` + `POST/KAT`/`PWCT`, `Module State Machine` (`Init -> POST/KAT -> Op/Quorum -> Err/Zeroize`), quorum-gated `A/B` firmware update, and mutual-auth TLS 1.3 termination (`Mbed TLS 3.6` + `0x11ED` hybrid patch) execute inside `R5F0` using on-die `256 KB` `TCM` + `256 KB` `OCM`.
2. **The Cortex-A53 Linux domain is an untrusted byte relay and housekeeping stub only:** `A53` terminates no TLS, parses no PKCS#11/gRPC commands, runs no `OpenSSL/nginx` crypto proxy inside the MPSoC, holds zero plaintext keys or Shamir shares, and has its Linux Device Tree stripped of `zynqmp-aes-gcm`, `eFUSE`, `PUF`, `remoteproc`, and `FPGA/PCAP` drivers. `A53` relays raw TLS ciphertext frames over a single non-cacheable **`libmetal UIO` shared-memory ring (`8-16 KiB` slots, `Conn-ID` mux, `IPI1`)**, forwards `MBK-Wrapped` backup blobs to external `SD`, and ships `ML-DSA-65` signed audit checkpoints over `Syslog-TLS`.
3. **Host-First API Layering & QEMU-to-Board Continuity:** Host applications connect through `libhsm_pkcs11.so` + `pkcs11-provider` (`PKCS#11 v3.2`), with `Windows CNG KSP` and `Java JCE/SunP11` layered over `libhsm_pkcs11.so` via `hsm-agent` (TLS pool, `4 KiB` max fragment). Inside R5F0, `crypto_hal.h` decouples `Classical SW` (`Mbed TLS 3.6` + `monocypher-ed25519`) and `Pre-Offload SW PQC` (`PQ Code Package`: `mlkem-native`, `mldsa-native`, `Keccak`) on QEMU/M1–3 from `PL FPGA` RTL offload (`[Must]` `RO-TRNG RCT/APT`, `Keccak-f[1600]`, `Dual-Mod NTT/INTT`, `ML-KEM`, `ML-DSA`; `[Should]` `AES-GCM`/`SHA-2`; `[Optional]` `ECC P-256/P-384`) on ZCU106 in M3–6.

### 1.3 Acronyms & Normative Standards
* **Acronyms:** `AAD` (Additional Authenticated Data), `AC` (Acceptance Criterion), `APT` (Adaptive Proportion Test), `APU` (Quad Cortex-A53), `ATCM`/`BTCM` (Tightly Coupled Memory A/B), `BBRAM` (Battery-Backed RAM), `CSU` (Configuration Security Unit), `DRK` (Device Root Key), `EEMI` (Embedded Energy Management Interface), `HAL` (Hardware Abstraction Layer), `ICD` (Interface Control Document), `IPI` (Inter-Processor Interrupt), `KAT` (Known Answer Test), `KEK_p` (Per-Partition Key Encryption Key), `MBK` (Master Backup Key), `OCM` (On-Chip Memory), `PL` (Programmable Logic), `PMUFW` (Platform Management Unit Firmware), `POST` (Power-On Self Test), `PUF` (Physically Unclonable Function), `PWCT` (Pair-Wise Consistency Test), `QSPI` (Quad-SPI Flash), `RBAC` (Role-Based Access Control), `RCT` (Repetition Count Test), `RPU` (Cortex-R5F Real-Time Processing Unit), `RTC` (Real-Time Clock), `SIEM` (Security Information and Event Management), `SMID` (System Master ID), `SO` (Security Officer), `TF-A` (Trusted Firmware-A `BL31`), `TRNG` (True Random Number Generator), `TTC` (Triple Timer Counter), `UIO` (Userspace I/O), `XMPU`/`XPPU` (Xilinx Memory/Peripheral Protection Unit).
* **Standards:** NIST FIPS 203 (`ML-KEM-768/1024`), FIPS 204 (`ML-DSA-65/87`), FIPS 197 (`AES-128/192/256`), SP 800-38D (`AES-GCM`), SP 800-38F (`AES-KW`/`KWP`), SP 800-90A (`CTR_DRBG`), SP 800-90B (`RCT`/`APT` entropy health tests), SP 800-108 (`KMAC`/`HKDF`), OASIS `PKCS#11 v3.2`, RFC 8032 (`Ed25519`), RFC 8446 / RFC 10024 (`SecP384r1MLKEM1024 [0x11ED]` Hybrid TLS 1.3).

---

## 2. Design Drivers, Hardware Firewalls & Security Invariants

### 2.1 Security Invariants & Silicon Firewalls
Programmed by **`FSBL` / `PMUFW` before Non-Secure `Cortex-A53` boots**, with **TF-A `BL31` relocated out of OCM into DDR (`ZYNQMP_ATF_MEM_BASE`)**:
1. **`[DDR_XMPU0..5]` (R5F DDR Boundary):** Locks `16 MiB` reserved R5F DDR (`W^X` code/rodata + `.bss`, non-cacheable `libmetal` ciphertext ring, and encrypted blobs ONLY). **Zero plaintext keys or TLS plaintext record buffers reside in external DDR.** Allows `RPU0`; blocks `A53` (outside shared ring aperture) / `FPD` / `PL`.
2. **`[OCM_XMPU]` (On-Chip SRAM Vault):** Locks `256 KB` `OCM` (`DRK` unwrap buffer, `KEK_p[2]`, active key slots, `CTR_DRBG` state, and `Mbed TLS 3.6` `4 KiB` plaintext record buffers) to **`RPU0` + `CSU DMA`** (only during `DRK` unwrap at boot); blocks `A53`.
3. **`[LPD_XPPU]` (RPU0 Peripheral Isolation):** Locks `RPU0` peripherals—**`QSPI/GQSPI`** (`64 KB` reg + `512 MB` linear key-blob/epoch flash), **Battery-Backed `RTC`**, **`IPI1`**, **`TTC3`** (per-boot sub-second timing only), and **`UART1`**—to `RPU0` `SMID` only; blocks `A53`. Unmaps `A53 HPM_FPD` from `PL` crypto apertures.
4. **`[PMUFW / XilPM]` (EEMI Lockdown):** Explicitly denies APU (`A53`) `EEMI` calls for **CSU AES/crypto (`zynqmp-aes-gcm`), `eFUSE`, `PUF`, `FPGA/PCAP` bitstream load/readback, and `RPU` resets/clocks**. Protects `BBRAM` and RPU lockstep state.
5. **`[XMPU_PL]` (`XAPP1353` PL Boundary):** Filters `M_AXI_HPM0_LPD` transactions into PL crypto/TRNG registers and PL-local `BRAM`: allows `RPU0 SMID` only; blocks `A53` and `FPD`. PL `AXI-DMA` reads/writes PL-local `BRAM` only (zero PS DDR master writes).
6. **Hardware Root of Trust (`CSU` + Boot Chain):** `CSU Boot ROM` -> `RSA-4096 FSBL` + `PMUFW` -> `ML-DSA-87` enclave FW verification -> `PL` bitstream authentication/encryption -> `XMPU`/`OCM_XMPU`/`XPPU`/`PMUFW` lock pre-A53 boot -> permanent `JTAG Disable` (release units only; dev units use boot-header mode until final delivery). Lid-interlock switch + `SYSMON` temp/voltage alarm wire into `CSU` tamper input to zeroize `BBRAM` on physical chassis units.

### 2.2 Locked Scope Decisions (Reconciled With References)
* **`3DES`, `CNG KSP`, and `Java JCE` (`REQ-03`, `REQ-17`):** Retained per [Functional_Requirements.csv](references/Functional_Requirements.csv). `Mbed TLS 3.6 LTS` provides `3DES` (Mbed TLS 4.0 removes it); `Windows CNG KSP` and `Java JCE / SunPKCS11` are implemented in Months 3–6 **layered on `libhsm_pkcs11.so`** after native `PKCS#11 v3.2`, `luxsh`, and the 4 use-case demos are proven.
* **Networking (`REQ-18`) & Mutual-Auth TLS (`REQ-19`):** Keeps practical ZCU106 AMP split: A53 Linux drives `GEM3` as a keyless raw TCP socket relay into R5F0's `Mbed TLS 3.6 + 0x11ED` TLS 1.3 terminator (using `ECDSA P-384` peer certs to avoid ML-DSA X.509 parsing inside Mbed TLS 3.6, while OpenSSL 3.5 PKI/Sign demos issue `ML-DSA-65/87` certs via PKCS#11).
* **MFA & Ceremony Trusted Path (`REQ-12`, `REQ-10`):** `PIV smart card + PIN` only via `pcsc-lite/ccid` (`FIDO2/OTP not used`); Shamir `M-of-N` shares live strictly on SO smart cards and cross via either `PIV Secure Messaging` or a declared `Trusted Ceremony Admin PC`.
* **ECC Acceleration Priority (`REQ-08`):** `SW Constant-Time ECC (P-256/P-384 & ECIES)` runs in Cortex-R5F0 software (`TCM`/`OCM`) for this 6-month prototype; an **`[Optional] ECC P-256/P-384 RTL`** slot is reserved in PL behind `crypto_hal.h`.
* **Deferred (`REQ-25`..`REQ-35`):** Tamper-resistant chassis/evidence/active mesh zeroization, FIPS 140-2/140-3 lab evaluation, key rotation, HSM cloning, HA, custom code execution, payment, IoT, blockchain.

---

## 3. System Context & Partitioning

Refer to [hsm_pqc_sw_architecture.txt](hsm_pqc_sw_architecture.txt) (canonical ASCII), [hsm_pqc_sw_architecture_overview.pdf](hsm_pqc_sw_architecture_overview.pdf) / [SVG](hsm_pqc_sw_architecture_overview.svg) (1-page overview), and [hsm_pqc_sw_architecture_detailed.pdf](hsm_pqc_sw_architecture_detailed.pdf) (2-page detailed `REQ-01..35`).

```mermaid
flowchart TB
    subgraph HOST["Host PC / Admin Workstation (Trusted Ceremony Path | No Ext Console/USB)"]
        P11["libhsm_pkcs11.so [Custom] + pkcs11-provider v3.2 [OSS]"]
        ADAPT["Windows CNG KSP + Java JCE/SunP11 (Layered on libhsm_pkcs11)"]
        AGENT["hsm-agent (TLS Pool, 4 KiB Frag) -> libhsm_rpc"]
        DEMOS["OpenSSL 3.5 CA (REQ-20) | nginx Server (REQ-21)\nFW Code Sign (REQ-23) | pyHanko PDF Sign (REQ-24)"]
        MGMT["luxsh CLI (REQ-19) | SIEM Syslog-TLS Collector (REQ-22)"]
        MFA["PC/SC PIV + PIN (PIV SecMsg / Trusted PC) | M-of-N SO Smart Cards"]
        ADAPT --> P11
        DEMOS --> P11
        P11 --> AGENT
        MGMT --> AGENT
        MFA --> MGMT
    end

    subgraph A53["Cortex-A53 Linux Non-Secure (Untrusted Relay | DT Stripped of AES/eFUSE/PUF/RPU/PCAP)"]
        TCP["Linux GEM3 Raw TLS Socket Relay\n(Zero Keys / Zero Parsers / No PL Master)"]
        IPC_A["libmetal UIO Ring + IPI1 (No remoteproc)\nConn-ID Mux | 8-16 KiB Non-Cacheable Slots"]
        PROXY["Ext Backup & Audit Proxy\nSigned Audit Syslog-TLS | MBK-Wrapped SD RPC"]
        TCP <--> IPC_A
        PROXY <--> IPC_A
    end

    FW["PS Hardware Firewalls (FSBL/PMUFW Pre-A53 Boot | BL31 in DDR)\nDDR_XMPU0..5 | OCM_XMPU (256KB) | LPD_XPPU (QSPI, RTC, IPI1, TTC3, UART1) | PMUFW EEMI Lock"]

    subgraph R5F["Cortex-R5F0 Lockstep FreeRTOS Enclave (256 KB TCM + 256 KB OCM Secrets | FSM: POST->Op->ErrLock)"]
        IPC_R["libmetal UIO RX (Copy-Before-Validate) + Fixed-ABI Mux\nMbed TLS 3.6 + 0x11ED Patch (ECDSA P-384 Certs, 4K Frag in OCM)"]
        POL["Module FSM (Init->POST/KAT->Op->ErrLock) | RBAC (3 Roles)\nShamir M-of-N | PIV Auth | Provisioning | A/B FW Update | PWCT"]
        KS["TCM+OCM Vault + RPU0 QSPI Store (Epoch, Salts, KMAC KEK_p[2], Versioned Blob Hdr)\nHSM-to-HSM Wrap (Peer ML-KEM-1024+KDF+KWP) | Battery RTC + Seq ML-DSA-65 Audit"]
        HAL["crypto_hal.h (SW <-> PL Offload Switch)"]
        SW_C["Mbed TLS 3.6 + monocypher-ed25519 (RFC 8032)\nSW ECC P-256/P-384 & ECIES | 3DES | AES | RSA"]
        SW_P["Pre-Offload SW PQC (M1-3 -> Replaced M4-6)\nmlkem-native | mldsa-native | Keccak | ACVP Compare"]
        DRV["XilSecure/XilSKey | RPU0 QSPI & RTC Drivers | PL AXI-DMA"]
        IPC_R --> POL --> KS --> HAL
        HAL --> SW_C
        HAL --> SW_P
        HAL --> DRV
    end

    subgraph SILICON["Root of Trust, On-Die Vault/QSPI & PL Crypto Engine"]
        BOOT["Boot RoT: CSU BootROM + RSA-4096 FSBL + PMUFW + ML-DSA-87 + A/B Rollback + PL Enc/Auth"]
        VAULT["RPU0 Vault: 256KB TCM + 256KB OCM + BBRAM/PUF 256b AES DRK (Unreadable)\nRPU0-Only QSPI (Enc Key Blobs, Salts, Monotonic Epoch, Audit Seq) + Battery RTC"]
        PL["PL Engine (XMPU_PL): [Must] RO-TRNG RCT/APT + Keccak + Dual-Mod NTT + ML-KEM + ML-DSA + BRAM DMA\n[Should] AES-GCM, SHA-2 RTL (CSU+SW fallback) | [Optional] ECC P-256/P-384 RTL"]
    end

    EXT["Outside Attached: SD Card / Host Backup & SIEM (REQ-15, REQ-22)\nMBK-Wrapped Backups (Shares ONLY on SO Cards) | ML-DSA-65 Audit Checkpoints"]

    AGENT <-- "GEM3 GbE Mutual-Auth TLS 1.3 (0x11ED + ECDSA P-384)" --> TCP
    IPC_A <--> FW <--> IPC_R
    DRV <--> VAULT
    DRV <-- "M_AXI_HPM0_LPD (RPU0 SMID Only)" --> PL
    BOOT -.-> R5F
    PROXY --> EXT
```

---

## 4. Runtime Flows, Key Hierarchy & Module Lifecycle

### 4.1 Hybrid TLS 1.3 Session & Copy-Before-Validate Flow
1. **Mutual-Auth Hybrid Handshake (`REQ-19`, `AC-4`):** Host client (`hsm-agent` / `luxsh`) connects over Rear `GEM3` TCP/IP; A53 relays raw TLS bytes into a `libmetal UIO` shared-memory slot (`Conn-ID` tagged) and rings `IPI1`.
2. **Copy-Before-Validate (`TOCTOU` Defense):** Because A53 Linux holds shared write access to the DDR ring descriptor memory, `R5F0` **copies the entire frame into private `OCM`/`TCM` before validating lengths, frame magic, or TLS records**.
3. **Key Establishment inside `OCM`:** `R5F0` terminates TLS 1.3 using custom `Mbed TLS 3.6` patch (`SecP384r1MLKEM1024 [0x11ED]` combining `ECDH-P384` + `mlkem-native`/PL `ML-KEM-1024`) with mutual **ECDSA P-384** peer certificates (`Device TLS Key` generated inside enclave, signed by offline CA; trusted admin/peer cert allowlist inside R5F enclave) and `4 KiB` max fragment size in `OCM`.

### 4.2 Module State Machine, Provisioning & A/B Update
* **Module State Machine (`Module FSM`):**
  * `INIT` -> `POST / KAT` (verify enclave image, `CTR_DRBG` health, `RO-TRNG` `RCT`/`APT`, algorithm KATs in `<= 5 s`) -> `OPERATIONAL` (normal crypto/policy ops) <-> `QUORUM / MAINTENANCE` (active M-of-N ceremony, provisioning, backup/restore, FW staging) -> **`HARD ERROR / ZEROIZED`** (latched on any `POST`, `PWCT`, `DRBG`, lockstep, or `XMPU`/`CSU` tamper fault: immediately wipes `OCM`/`TCM` secret slots and denies all crypto service).
* **Provisioning Ceremony (`REQ-07,09,10`):** Executed on a trusted ceremony path (boot-header dev mode or pre-sealing manufacturing step): `XilSKey` PUF registration -> `DRK` (256-bit unreadable `BBRAM` or `PUF` black key) -> eFUSE PK0/rollback/secure hashes -> optional external certified RNG seed ingestion into `CTR_DRBG` -> Initial SO & `2` partitions created -> `JTAG Disable` on release units.
* **Quorum-Gated `A/B` Firmware Update (`REQ-09,10`):** `A53` delivers a signed update image over TLS/IPC; `R5F0` requires active `SO M-of-N` quorum + `ML-DSA-87` signature verification + monotonic version check -> writes inactive `QSPI` slot (`A` or `B`) -> triggers reboot and confirms service-ready before committing monotonic version counter (`eFUSE`/`QSPI`).

### 4.3 Key Hierarchy, Partition Isolation & `RPU0` QSPI Store (`REQ-02,13..16`)
1. **Unreadable Hardware `DRK` (256-bit):** Bound in `BBRAM` / `PUF` (`XilSKey`/`XilSecure`, unwrapped into `OCM` via `CSU DMA` at boot on ZCU106; deterministic simulated test root key on QEMU). `DRK` and derived `KEK_p[2]` live strictly in on-die `256 KB` `TCM` / `256 KB` `OCM` (never external DDR).
2. **`2` Logical Partitions (`KEK_p[2]`) + `QSPI_Epoch` Anti-Rollback:**
   * Each partition (`partition_id in {0, 1}`) derives `KEK_p = KDF(DRK, partition_salt, "LUXYD-KEK-P" || partition_id)` using **`SP 800-108` `KMAC` or `HKDF-SHA256`** inside `OCM`.
   * Partition salts, encrypted `AES-256-GCM` key blobs (`Versioned Blob Hdr`), and a monotonic **`QSPI_Epoch`** counter live in **`RPU0`-Exclusive `QSPI` flash** (locked via `LPD_XPPU`). Every blob binds `AAD = (header_ver || partition_id || QSPI_Epoch || key_handle || alg || CKA_EXTRACTABLE=0)` — thwarting A53 rollback attacks on deleted keys.
3. **Crypto-Erase (`REQ-16`):** Destroying a partition increments/rotates `QSPI_Epoch`, zeroizes `partition_salt`, `KEK_p`, and active slots (`TCM`/`OCM`), and scrubs flash sector metadata; active slot buffers are wiped after every cryptographic operation.
4. **Backup, Restore & HSM-to-HSM Wrap (`REQ-06,15`):**
   * **Backup (`MBK-Wrapped`):** Backups are wrapped under `MBK` (`AES-256-KWP`) and written to external `SD` via A53 proxy; `M-of-N` Shamir shares of `MBK` exist **solely on SO smart cards** (never stored on SD or QSPI). Restore requires presenting `M` SO shares + peer/device authentication.
   * **HSM-to-HSM Export (`REQ-06`):** Enclave Key Store invokes `crypto_hal` (`ML-KEM-1024` + KDF + `AES-256-KWP`) against a **pre-authenticated peer HSM public key**.

### 4.4 Access Control & Tamper-Evident Audit (`REQ-10..12, REQ-22`)
* **RBAC & MFA:** Fixed `3`-role command matrix (`SO`, `Crypto User`, `Auditor`) inside `R5F0`; `PIV + PIN` challenge-response over `PC/SC` (`5`-failure lockout).
* **Hash-Chained Audit Log:** Every event appends `entry_hash = SHA256(prev_hash || qspi_seq || rtc_time || actor_role || part_id || opcode || status)` (zero PINs or key material; timestamp from `RPU0`-locked `Battery RTC`, sequence persisted in `RPU0 QSPI`, sub-second elapsed timer from `TTC3`). Exports and periodic checkpoints are signed with **`ML-DSA-65`** and shipped over `Syslog-TLS` via A53 proxy.

---

## 5. Planned Module & File Architecture (Pre-Implementation Layout)

| Target Component | Planned Artifact / Interface | Responsibility |
| :--- | :--- | :--- |
| **Shared Wire ABI** | `hsm_abi.h`, `crypto_hal.h`, `hal_pl_dma.h` | Fixed packed command opcodes, versioned key-blob header, SW/HW crypto HAL, and PL BRAM descriptor ring ABI |
| **Host Stack (`SW`)** | `libhsm_pkcs11.so`, `libhsm_rpc`, `hsm-agent`, `luxsh`, CNG/JCE adapters | Native `PKCS#11 v3.2` + `pkcs11-provider` bridge, TLS connection pool (`4 KiB` max frag), `luxsh` CLI, `PC/SC` PIV MFA, `CNG KSP` / `Java JCE/SunP11` adapters |
| **A53 Stub (`LL-2`)** | Hardened `linux-xlnx` DT, `a53_relay` (`libmetal UIO`), `backup_audit_proxy` | Non-secure `GEM3` raw TCP byte relay, uncached `libmetal UIO` slot forwarder (`IPI1`), external `SD` backup & `Syslog-TLS` forwarder |
| **R5F0 Enclave (`RTOS`, `LL-1`)** | `enclave_main` (FreeRTOS static tasks), `tls13_0x11ed`, `rbac_quorum`, `key_store`, `audit_log`, `rpu_qspi_rtc` | Lockstep FreeRTOS `Module FSM`, Copy-Before-Validate IPC, patched `Mbed TLS 3.6`, `TCM`/`OCM` vault, `KMAC`/`HKDF` + `QSPI_Epoch`, `Battery RTC + Seq` log, `A/B` FW updater |
| **Boot & Drivers (`LL-2`)** | `FSBL`/`PMUFW` isolation config, `ZYNQMP_ATF_MEM_BASE`, `XilSecure`/`XilSKey`, `pl_dma_drv` | `DDR_XMPU`/`OCM_XMPU`/`LPD_XPPU`/`PMUFW` locks, `BOOT.bin` signing, `XilSKey` DRK unwrap, `PL MMIO + BRAM AXI-DMA` synchronous/IRQ driver |
| **PL RTL (`FPGA`)** | `xmpu_pl`, `ro_trng_90b`, `keccak_f1600`, `dual_ntt`, `mlkem_ip`, `mldsa_ip`, `aes_sha2_ip`, `bram_axi_dma` | `XMPU_PL` SMID guard, `[Must]` `RO-TRNG` + `Keccak` + `NTT` + `ML-KEM` + `ML-DSA`, `[Should]` `AES-GCM`/`SHA-2`, `[Optional]` `ECC P-256/384` |

---

## 6. Cortex-R5F0 Memory Map, IPC & Flash Split

### 6.1 Memory Map & Hardware Firewall Allocation

| Memory / Peripheral | Address / Size | Firewall / MPU Enforcement | Locked Placement |
| :--- | :--- | :--- | :--- |
| **`ATCM` / `BTCM` (Lockstep)** | `128 KB + 128 KB` (`256 KB`) | `RPU0` private; `MPU` `XN` on data | Vector table, `.boot`, ISR/task stacks, constant-time `GF(2^8)` Shamir / `SW ECC` / zeroize routines, active slot scratchpad |
| **`OCM` Vault** | `256 KB` | **`[OCM_XMPU]`** (`RPU0` + boot-time `CSU DMA`); **`BL31` relocated to DDR (`ZYNQMP_ATF_MEM_BASE`)** | `DRK` unwrap buffer, `KEK_p[2]`, `MBK` active slot, `CTR_DRBG` state, `Mbed TLS 3.6` `4 KiB` plaintext TLS record buffers & peer cert allowlist |
| **R5F `16 MiB` DDR Window** | `8 MiB` ELF + `8 MiB` Data/Blobs | **`[DDR_XMPU0..5]`** (`RPU0`-only, `W^X` `.text` RX / `.rodata` RO / `.bss` `XN`; **zero plaintext keys/TLS buffers**) | FreeRTOS, `libmetal`, `Mbed TLS 3.6`, `monocypher-ed25519`, `PQ Code Package`, enclave firmware, encrypted blob cache |
| **`libmetal UIO` Ring** | Shared NS DDR (`8-16 KiB` slots) | Shared `A53 <-> RPU0`; **Non-Cacheable `MPU` on R5F + uncached `UIO` DMA on Linux** | Opaque TLS ciphertext frames, `Conn-ID` mux headers, encrypted `SD` backup / signed `Syslog-TLS` handoff (Copy-Before-Validate on `R5F0`) |
| **`LPD` Peripherals** | `QSPI`, `Battery RTC`, `IPI1`, `TTC3`, `UART1` | **`[LPD_XPPU]`** (`RPU0` `SMID` only; `HPM_FPD` unmapped) | `QSPI` monotonic epoch/key blobs/salts/`A-B` slots, wall-clock `RTC`, doorbell `IPI1`, per-boot `TTC3` |

### 6.2 Physical Non-Volatile Flash Split (Boot vs Secrets)
* **`SD` / `eMMC` (Cortex-A53 Accessible):** Stores `BOOT.bin` (if SD boot), signed Linux FIT `image.ub`, read-only `dm-verity` rootfs, and **external `MBK-Wrapped` backup blobs / signed `ML-DSA-65` audit archive** (zero plaintext keys).
* **`RPU0`-Exclusive `QSPI` (`LPD_XPPU` `64 KB` ctrl + `512 MB` linear aperture):** Owned solely by `RPU0` after `FSBL` handoff. Stores **partition salts, `QSPI_Epoch`, audit sequence counter, versioned `AES-256-GCM` key blobs, and `A/B` signed enclave firmware slots** (programmed directly by `R5F0` during quorum-gated updates).

### 6.3 IPC Simplification (`libmetal UIO` Ring Replaces `496 B` Chunking)
Upstream `OpenAMP RPMsg` (`496 B` payload MTU) forces excessive IPI chunking for `ML-DSA-87` (`4,627 B` signature / `4,896 B` sk) and `ML-KEM-1024` (`1,568 B` ct/ek). Therefore **custom `16 B` RPMsg chunking/reassembly and Linux `remoteproc` are eliminated** in favor of one **zero-copy non-cacheable `libmetal UIO` shared-memory ring (`8-16 KiB` slots, `Conn-ID` multiplexed, `IPI1` doorbell)** with mandatory **`R5F0` Copy-Before-Validate** into `OCM`/`TCM`.

---

## 7. Requirements (`REQ-01..35`) & Acceptance (`AC-1..19`) Alignment Summary

* **Requirements `REQ-01`..`REQ-24`:** 100% mapped across Host (`SW`), A53 Relay (`LL-2`), R5F0 Enclave (`RTOS`, `LL-1`), and PL (`FPGA`); `REQ-25`..`REQ-35` remain `0 - Deferred`. See [hsm_pqc_task_roadmap.xlsx](hsm_pqc_task_roadmap.xlsx) (`REQ-01..35 Traceability` sheet) and [TASK_PLAN.md](TASK_PLAN.md).
* **Key Reconciliation vs Grant Proposal `AC-1..AC-19`:**
  * `AC-1`..`AC-13`, `AC-15`..`AC-19` align directly (with `2` partitions matching `Functional_Requirements.csv` vs `3` in proposal text, and `ECDSA P-384` TLS certs + `ML-DSA-65/87` CA/Sign demos).
  * `AC-14` (`CIF-01` / `REQ-17`): Grant Proposal excludes `JCA/JCE` and defers `CNG`; per CSV scope lock, `Windows CNG KSP` and `Java JCE/SunP11` are scheduled in Months 3–6 layered cleanly above native `libhsm_pkcs11.so`.
  * `3DES` (`REQ-03` / `CCF-03`): Retained in `Mbed TLS 3.6 LTS` per CSV (explicitly flagged vs NIST SP 800-131A disallowance noted in Proposal Sec 1.4).
