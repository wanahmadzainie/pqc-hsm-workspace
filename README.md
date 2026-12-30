# PQC HSM Workspace (`Zynq UltraScale+ MPSoC ZCU106`)

Bootstrap repository for the Post-Quantum Cryptography Hardware Security Module (`PQC HSM`) targeting **AMD Zynq UltraScale+ MPSoC ZCU106** (`Cortex-A53` Linux + lockstep `Cortex-R5F0` FreeRTOS + `MicroBlaze` PMU).

The Yocto / AMD EDF (`rel-v2026.1`) BSP and multi-arch QEMU builder lives in the separate [`zynqmp-builder-yocto`](https://github.com/wanahmadzainie/zynqmp-builder-yocto) repository and is cloned on demand (gitignored) or referenced via `YOCTO_DIR`.

## Directory Layout

```text
pqc-hsm-workspace/
├── .clang-format                 # C/C++ formatting rules (LLVM-based, 4-space, 100-col)
├── .clang-tidy                   # Static analysis checks (bugprone, cert, clang-analyzer, misc, perf)
├── .editorconfig                 # Cross-OS editor settings (UTF-8, LF, indentation)
├── .gitattributes                # Enforces LF on source/scripts/hooks/configs across OSes
├── .githooks/                    # Shared pre-commit & commit-msg policy/DCO hooks
├── .gitignore                    # Ignores /build/, /out/, /zynqmp-builder-yocto/, exported /artifacts/
├── CMakeLists.txt                # Multi-domain root CMake build (HOST, APU, RPU)
├── CMakePresets.json             # 4 presets (host-debug, host-asan, a53-linux, r5-enclave) + ctest
├── CONTRIBUTING.md               # Security, ABI, language, mixed-OS, hooks, and CI gate rules
├── README.md                     # Quickstart: layout, CMake presets, SDKs, platform.sh, QEMU
├── include/hsm/                  # Frozen C11/C++-safe ABI headers (zero OS/libc deps)
├── cmake/                        # hardening.cmake (-fanalyzer, ASan/UBSan), A53/R5 toolchains
├── common/                       # C11 static library (hsm_common): ABI version, ct_mem, ring
├── firmware/rpu/                 # Lockstep Cortex-R5F0 FreeRTOS enclave (C11)
├── apu/                          # Cortex-A53 Linux daemons (C++20 linking hsm_common)
├── host/                         # Host x86_64 CLI/libraries (C++20 linking hsm_common)
├── tests/                        # Host C11 & C++ ABI layout unit tests (+ kat/integration/negative)
├── ci/
│   ├── check_policy.sh           # LF, SPDX, naming, header guards, unsafe API & R5F0 zero-heap gate
│   ├── check_lint.sh             # clang-format and clang-tidy runner (optional offline skip)
│   └── run_ci.sh                 # Full policy + 4-preset build + debug/ASan ctest + lint gate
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

See [CONTRIBUTING.md](CONTRIBUTING.md) for security/enclave rules, ABI discipline, formatting, and commit sign-off requirements.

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

## SDK Installation & Multi-Arch CMake Builds (QEMU Rapid Prototyping)

Install the exported Yocto SDK installers from `artifacts/sdk/` into `$HOME/.local/pqc-hsm-sdk/{a53,r5}`:

```bash
mkdir -p "$HOME/.local/pqc-hsm-sdk/a53" "$HOME/.local/pqc-hsm-sdk/r5"
./artifacts/sdk/zcu106-hsm-glibc-x86_64-*-toolchain-*.sh -y -d "$HOME/.local/pqc-hsm-sdk/a53"
./artifacts/sdk/zcu106-hsm-r5-freertos-x86_64-toolchain-*.sh -y -d "$HOME/.local/pqc-hsm-sdk/r5"
```

Enable shared Git hooks once per clone (enforces CRLF, SPDX, naming, header guards, no-heap R5F0 rules, subsystem commit prefixes, and DCO `Signed-off-by:`):

```bash
git config core.hooksPath .githooks
```

Run the full policy, 4-preset build (`host-debug`, `host-asan`, `a53-linux`, `r5-enclave`), Host debug + ASan/UBSan `ctest`, R5F0 zero-heap ELF check, and lint gate via `./ci/run_ci.sh`:

```bash
./ci/run_ci.sh
# Or run individual gates:
./ci/check_policy.sh
./ci/check_lint.sh
```

Or invoke individual CMake presets directly:

```bash
export A53_SDK_DIR="$HOME/.local/pqc-hsm-sdk/a53"
export R5_SDK_DIR="$HOME/.local/pqc-hsm-sdk/r5"

# 1. Host x86_64 (common, host, C11 & C++ ABI unit tests)
cmake --preset host-debug
cmake --build --preset host-debug
ctest --preset host-debug --output-on-failure

# 2. Host x86_64 with ASan + UBSan
cmake --preset host-asan
cmake --build --preset host-asan
ctest --preset host-asan --output-on-failure

# 3. Cortex-A53 Linux (common, apu)
cmake --preset a53-linux
cmake --build --preset a53-linux

# 4. Cortex-R5F0 FreeRTOS enclave (common, firmware/rpu)
cmake --preset r5-enclave
cmake --build --preset r5-enclave
```

> **SDK-Bundled Build Tools:** `./ci/run_ci.sh` automatically uses the Yocto SDK's bundled `cmake` (`3.28.3`), `ctest`, and `ninja` (`1.11.1`) without sourcing `environment-setup-*` (so cross-compile variables never leak across presets). On hosts without CMake >= 3.25 or Ninja installed, invoke the SDK's `cmake`/`ctest` directly for manual preset commands:
> ```bash
> SDK_BIN="$A53_SDK_DIR/sysroots/x86_64-pokysdk-linux/usr/bin"
> PATH="$PATH:$SDK_BIN" "$SDK_BIN/cmake" --preset host-debug -DCMAKE_MAKE_PROGRAM="$SDK_BIN/ninja"
> PATH="$PATH:$SDK_BIN" "$SDK_BIN/cmake" --build --preset host-debug
> PATH="$PATH:$SDK_BIN" "$SDK_BIN/ctest" --preset host-debug --output-on-failure
> ```

### Mixed-OS Development (Linux, Windows, macOS)

Source editing works natively on **Linux, Windows, and macOS** (`.gitattributes` enforces LF line endings and `.editorconfig` / `.clang-format` standardize formatting). However, the exported Yocto SDK installers (`artifacts/sdk/*.sh`) and multi-arch QEMU runtime are **Linux `x86_64`** binaries — Windows and macOS developers should run the `a53-linux`, `r5-enclave`, and `./ci/run_ci.sh` build gates inside **Docker** or **WSL 2 (Ubuntu 24.04)**. See [CONTRIBUTING.md](CONTRIBUTING.md) for cross-OS filename/include-case rules and commit workflow.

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
