# Contributing to `pqc-hsm-workspace`

This repository implements a multi-architecture Post-Quantum Cryptography Hardware Security Module
(`HSM`) targeting Host x86_64 simulation, Cortex-A53 Linux (`apu/`), and lockstep Cortex-R5F0
FreeRTOS (`firmware/rpu/`). All contributors across Linux, Windows, and macOS must follow these
engineering and security rules.

## 1. Security & Enclave Rules
- **Zero plaintext secrets outside R5F0 TCM + OCM:** Private keys, DRBG seeds/state, TLS session
  secrets, and unwrapped key material must never reside in DDR, Linux memory (`apu/`), or host
  memory (`host/`).
- **Mandatory secret hygiene:** Always wipe sensitive buffers before scope exit with `hsm_zeroize()`
  (`common/util/ct_mem.h`) and compare MACs, digests, tags, or secret values exclusively with
  constant-time `hsm_ct_memcmp()`.
- **Deterministic enclave runtime (`firmware/rpu/`):** No dynamic heap allocation (`malloc`/`calloc`/
  `realloc`/`new`), no C++ exceptions (`-fno-exceptions`), and no RTTI (`-fno-rtti`).

## 2. Language & ABI Rules
- **C11 core:** `include/hsm/`, `common/`, and `firmware/rpu/` must be strict C11 (`-std=c11`) with
  zero OS/libc dependencies in `include/hsm/` beyond `<stdint.h>` and `<stddef.h>`.
- **C++20/17 userspace:** `apu/` and `host/` may use C++20 (or C++17 where constrained) and link
  against the C11 `hsm_common` static library.
- **Frozen ABI contracts (`include/hsm/*.h`):**
  - Every header must be cleanly consumable from both C11 and C++ (`#ifdef __cplusplus extern "C"`).
  - Use fixed-width types (`uint8_t`, `uint32_t`, `uint64_t`), natural alignment (no
    `__attribute__((packed))`), explicit reserved padding fields, and `HSM_STATIC_ASSERT` checks for
    total struct size and critical field offsets.
  - Any ABI change **must** update both `tests/unit/test_abi_layout.c` and
    `tests/unit/test_abi_layout.cpp`.

## 3. Mixed-OS & File Conventions
- **Line endings:** `.gitattributes` enforces LF (`eol=lf`) on all source, build, config, and
  script files. Configure Git on Windows with `git config core.autocrlf input`.
- **Naming & include case:** Use strict `lowercase_snake_case` filenames and exact-case `#include`
  paths (e.g., `#include "hsm/hsm_abi.h"`) so Windows/macOS case-insensitive filesystems never
  introduce Linux CI build breaks.
- **Baseline file header convention:**
  - Begin every `.c`, `.h`, `.cpp`, `.hpp`, `.cmake`, `CMakeLists.txt`, and `.sh` file with
    `SPDX-License-Identifier: LicenseRef-Proprietary` (do not embed per-file copyright names).
  - Keep third-party open-source dependencies cleanly separated from proprietary code (never mix
    external OSS code into proprietary source files; track external licenses/notices separately,
    and keep GPL kernel/BSP components isolated in `zynqmp-builder-yocto`).
  - Use include guards of the form `HSM_<SUBSYSTEM>_<NAME>_H` (or `HSM_<NAME>_H` for `include/hsm/`).
  - Wrap public C header declarations in `#ifdef __cplusplus extern "C" { #endif`.
  - *Note:* Standalone file templates are intentionally deferred until QEMU prototyping modules
    stabilize; use the scaffolded files in `include/hsm/`, `common/`, `firmware/rpu/`, `apu/`,
    `host/`, and `tests/unit/` as live references.

## 4. Formatting, Static Analysis & Build Gates
- Follow `.editorconfig`, `.clang-format`, and `.clang-tidy` (4-space indent for
  C/C++/CMake/Shell/Python, 100-col limit, LF endings, `bugprone-*`/`cert-*`/`clang-analyzer-*`/
  `misc-*`/`performance-*` with `misc-no-recursion` enabled).
- All targets build with `-Wall -Wextra -Werror -Wpedantic -Wshadow -Wconversion`; `common/` and
  `firmware/rpu/` C translation units also run GCC `-fanalyzer`, and `host-asan` runs Host tests
  under AddressSanitizer and UndefinedBehaviorSanitizer.
- Automated enforcement scripts:
  - `./ci/check_policy.sh` — enforces LF-only, SPDX headers, `lowercase_snake_case` filenames,
    `HSM_*_H` include guards, `extern "C"` on `include/hsm/*.h`, zero banned unsafe C APIs
    (`strcpy`/`strcat`/`sprintf`/`vsprintf`/`gets`), C11-only + zero heap in `firmware/rpu/`, and
    zero heap symbols in `hsm_r5_smoke.elf`.
  - `./ci/check_lint.sh` — runs `clang-format --dry-run --Werror` and `clang-tidy -p build/host-debug`
    when installed (set `HSM_CI_REQUIRE_CLANG_TOOLS=1` to fail if missing).
  - `./ci/run_ci.sh` — **must** pass before pushing (runs `check_policy.sh`, builds all 4 presets
    `host-debug`, `host-asan`, `a53-linux`, `r5-enclave`, runs `ctest` on `host-debug` and
    `host-asan`, verifies R5F0 ELF zero-heap, and runs `check_lint.sh`).

### Workflow for Adding New `.c`, `.cpp`, or `.h` Files
1. Name the file using strict `lowercase_snake_case` in its domain directory (`include/hsm/`,
   `common/`, `firmware/rpu/` [C11 only], `apu/`, `host/`, or `tests/`).
2. Add `/* SPDX-License-Identifier: LicenseRef-Proprietary */` on line 1 (for `.h` files, add
   matching `#ifndef HSM_<SUBSYSTEM>_<NAME>_H` / `#define` guards, plus `#ifdef __cplusplus` /
   `extern "C"` for `include/hsm/*.h` and C headers used by C++).
3. Register the source file in the local `CMakeLists.txt` and apply `hsm_apply_hardening(...)`.
4. Run `./ci/check_policy.sh`, `./ci/run_ci.sh`, and `./ci/check_lint.sh` before committing.

## 5. Git Hooks & Workflow
- Enable the shared repository hooks once per clone:
  ```bash
  git config core.hooksPath .githooks
  ```
  - `.githooks/pre-commit` validates staged files against CRLF, SPDX, naming, header guard, unsafe
    API, R5F0 zero-heap, and `clang-format` rules.
  - `.githooks/commit-msg` enforces valid subsystem prefixes (`abi`, `rpu`, `apu`, `host`, `common`,
    `tests`, `build`, `ci`, `docs`, `scripts`, `platform`) and mandatory DCO `Signed-off-by:`
    trailers (`git commit -s`).
- Never commit `build/`, `out/`, `CMakeUserPresets.json`, exported `artifacts/` outputs, private
  keys, or credentials.
