# Security Policy & Non-Negotiable Architecture Invariants

This repository implements the Post-Quantum Cryptography Hardware Security Module (`PQC HSM`) on AMD Zynq UltraScale+ MPSoC (`ZCU106`), governed by [docs/HSM_PQC_SADS.md](docs/HSM_PQC_SADS.md) and [docs/hsm_pqc_sw_architecture.txt](docs/hsm_pqc_sw_architecture.txt).

## Architectural Security Invariants

1. **Cryptographic Boundary Isolation (`Cortex-R5F0` + `PL`):**
   - `R5F0` lockstep FreeRTOS + `PL` crypto RTL is the sole runtime cryptographic boundary.
   - `Cortex-A53` Linux (`linux/`) is strictly an untrusted raw byte relay (`GEM3` <-> `libmetal UIO` + `IPI1`) and carries **zero** plaintext keys, TLS termination, PKCS#11 parsers, or crypto hardware drivers (`AES`, `eFUSE`, `PUF`, `remoteproc`, `PCAP`).
2. **Zero Plaintext in External DDR:**
   - All `DRK`, `KEK_p[2]`, `MBK`, active key slots, `CTR_DRBG` state, and `Mbed TLS 3.6` `4 KiB` plaintext TLS record buffers must reside exclusively inside on-die `256 KB` `TCM` + `256 KB` `OCM`.
   - Inbound frames from the shared DDR `libmetal UIO` ring must pass mandatory **Copy-Before-Validate** into private `OCM`/`TCM` before length or header inspection.
3. **Zero Heap Allocation & Zero Mock Code in Production Enclave Builds:**
   - Dynamic allocation (`malloc`/`calloc`/`realloc`/`free`) is prohibited in `enclave/`.
   - Simulated drivers (`enclave/drivers/qemu_sim/`) and CI soft-token mocks (`tools/dev_fixtures/soft_piv/`) must never be linked into `r5f-zcu106-prod` targets.
4. **No Secrets or Production Keys in Git:**
   - Private keys, certificates, keystores, and raw FPGA bitstreams must never be committed. Generate ephemeral test credentials at runtime inside `tools/dev_fixtures/`.
   - Install git hooks via `git config core.hooksPath tools/hooks` after cloning.

## Vulnerability Reporting

Do not open public issues for suspected cryptographic weaknesses, bypasses of `XMPU`/`XPPU`/`XMPU_PL` isolation, side-channel findings, or leaked credentials. Contact the repository maintainers directly via private team channels (`wzainie@willowglen.asia`).
