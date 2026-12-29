# PQC HSM Workspace (`Zynq UltraScale+ MPSoC ZCU106`)

Bootstrap repository for the Post-Quantum Cryptography Hardware Security Module (`PQC HSM`) targeting **AMD Zynq UltraScale+ MPSoC ZCU106** (`Cortex-A53` Linux + lockstep `Cortex-R5F0` FreeRTOS + `MicroBlaze` PMU).

The Yocto / AMD EDF (`rel-v2026.1`) BSP and multi-arch QEMU builder lives in the separate [`zynqmp-builder-yocto`](https://github.com/wanahmadzainie/zynqmp-builder-yocto) repository and is cloned on demand (gitignored) or referenced via `YOCTO_DIR`.

## Directory Layout

```text
pqc-hsm-workspace/
├── .gitignore                    # Ignores /zynqmp-builder-yocto/ and exported /artifacts/ outputs
├── README.md                     # Quickstart: layout, platform.sh stages, SDK install, QEMU
├── docs/
│   └── .gitkeep                  # Architecture, SADS, ICDs, roadmap, and reference docs
├── scripts/
│   └── platform.sh               # Executable stage-by-stage Yocto, artifact export & QEMU helper
├── zynqmp-builder-yocto/         # [OPTIONAL, gitignored] Created on demand by platform.sh checkout
└── artifacts/                    # Tracked empty dirs via .gitkeep; exported outputs are gitignored
    ├── .gitkeep
    ├── BUILD_INFO.txt            # [GITIGNORED] Export timestamp, MACHINE, and git SHAs
    ├── SHA256SUMS                # [GITIGNORED] SHA-256 checksums for exported artifacts
    ├── sdk/                      # Tracked via .gitkeep; R5F FreeRTOS & A53 Linux SDK installers (.sh, .manifest)
    │   └── .gitkeep
    └── qemu/                     # Tracked via .gitkeep; QEMU images and helper scripts
        ├── .gitkeep
        ├── images/               # [GITIGNORED] Boot, kernel, DTB, PMU FW, rootfs, qemuboot.conf, R5 ELF
        └── scripts/              # [GITIGNORED] run-qemu.sh, verify-qemu.py
```

## Prerequisites

- **Linux x86_64 host** (or Windows **WSL 2** with Ubuntu 24.04) with Git, Bash, Python 3, and `sha256sum`.
- **Docker Engine + Docker Compose plugin** (`docker compose version`) when building Yocto via the `zynqmp-builder-yocto` container (or run directly inside an existing Yocto build container with `EXEC_MODE=local`).
- ~100 GB free disk space and >= 16–32 GB RAM if building Yocto from scratch.

## Quickstart (`scripts/platform.sh`)

Inspect available stages and current workspace state:

```bash
./scripts/platform.sh --help
./scripts/platform.sh status
```

### Stage-by-Stage Yocto Build & Artifact Export

```bash
# 1. Clone zynqmp-builder-yocto on demand into ./zynqmp-builder-yocto (gitignored)
./scripts/platform.sh checkout

# 2. Fetch pinned AMD EDF rel-v2026.1 layers (if missing) and init build/conf/* & dev keys
./scripts/platform.sh init

# 3. Build A53 Linux image + R5F0 FreeRTOS firmware
./scripts/platform.sh image                         # default: zcu106-hsm-image (prod dm-verity)
./scripts/platform.sh image --dev                   # development image (zcu106-hsm-image-dev)
# or: ./scripts/platform.sh image all

# 4. Build A53 Linux and R5F0 FreeRTOS SDK installers
./scripts/platform.sh sdk                           # default: zcu106-hsm-image

# 5. Export portable SDKs, QEMU images/scripts, BUILD_INFO.txt, and SHA256SUMS
./scripts/platform.sh export
./scripts/platform.sh verify-artifacts
```

Or run the full pipeline in one command:

```bash
./scripts/platform.sh all
```

> **Reusing an existing `zynqmp-builder-yocto` checkout:**
> If `zynqmp-builder-yocto` is already cloned and built elsewhere on the host, point `YOCTO_DIR` to it (skipping `checkout`):
> ```bash
> YOCTO_DIR=/path/to/zynqmp-builder-yocto ./scripts/platform.sh export
> ```

### Key Environment Overrides

| Variable | Default | Purpose |
| :--- | :--- | :--- |
| `YOCTO_DIR` | `./zynqmp-builder-yocto` | Path to `zynqmp-builder-yocto` checkout |
| `YOCTO_URL` | `https://github.com/wanahmadzainie/zynqmp-builder-yocto.git` | Git URL used by `platform.sh checkout` |
| `YOCTO_REF` | `master` | Branch or tag checked out by `platform.sh checkout` |
| `EXEC_MODE` | `auto` (`docker` \| `local`) | Run Yocto scripts inside Docker container or directly (`--native` / `--docker`) |
| `ARTIFACTS_DIR` | `./artifacts` | Export destination directory |
| `SDK_INSTALL_DIR` | `./sdk` | Target directory for `platform.sh install-sdks` |
| `HSM_R5_EARLY_BOOT` | `1` (upstream default) | `1`: R5F0 booted early from signed `boot.bin`; `0`: dynamic `remoteproc0` |

## SDK Installation & Usage

Install both exported SDK installers into `./sdk/{linux,freertos-r5}` (gitignored):

```bash
./scripts/platform.sh install-sdks
# or specify a custom destination:
./scripts/platform.sh install-sdks /opt/pqc-hsm-sdk
```

Source the installed environment before cross-compiling:

```bash
# Cortex-A53 Linux (aarch64-poky-linux)
source ./sdk/linux/environment-setup-cortexa72-cortexa53-poky-linux
cmake -S path/to/linux-app -B build-linux -G Ninja
cmake --build build-linux

# Cortex-R5F0 FreeRTOS (arm-xilinx-eabi, 256 KiB lockstep TCM + rproc0 DDR)
source ./sdk/freertos-r5/environment-setup-cortexr5-vfpv3d16-xilinx-eabi
cmake -S path/to/r5-app -B build-r5 -G Ninja
cmake --build build-r5
```

## Multi-Arch QEMU & Automated Verification

Launch interactive ZCU106 multi-arch QEMU (MicroBlaze PMU + Cortex-A53 Linux + Cortex-R5F0 FreeRTOS):

```bash
./scripts/platform.sh qemu                          # auto-selects built image
./scripts/platform.sh qemu --dev                    # development image (zcu106-hsm-image-dev)
```

Inside QEMU:
- Exit QEMU: `Ctrl+A` then `X`
- Dev SSH (when running via Docker Compose defaults): `ssh -p 22222 root@localhost`
- Dev R5F0 OpenAMP echo check inside Linux guest: `r5-freertos-demo`

Run automated PTY boot, R5F0 lockstep/UART1, XMPU/verified-boot, and negative tamper verification:

```bash
./scripts/platform.sh verify                        # auto-selects built image
./scripts/platform.sh verify --dev                  # dev image + RPMsg demo
./scripts/platform.sh verify --all --negative-tamper
```

> **Note on `artifacts/qemu/`:** The exported `artifacts/qemu/scripts/{run-qemu.sh,verify-qemu.py}` files are archival copies from `zynqmp-builder-yocto/scripts/`; executing multi-arch QEMU still requires the Yocto-built `qemu-system-amd-fpga-multiarch` runtime (`runqemu`, `parted`, `mtools`, and `uninative`) via `./scripts/platform.sh qemu` / `verify`.
