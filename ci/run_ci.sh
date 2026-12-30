#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-Proprietary
# Enforce HSM policies, build all presets (host-debug, host-asan, a53-linux, r5-enclave),
# run Host debug & ASan/UBSan tests, verify R5F0 zero-heap ELF, and run lint checks.

set -euo pipefail

SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_NAME
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly REPO_ROOT

usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [-h|--help]

Runs the full multi-architecture policy, build, sanitizer, test, and lint gate using
the Yocto SDK's bundled cmake, ctest, and ninja (without sourcing environment-setup-*):
  1. ci/check_policy.sh  (source & header policy checks)
  2. host-debug          (native x86_64: common, host, tests + ctest)
  3. host-asan           (native x86_64 ASan + UBSan + ctest)
  4. a53-linux           (Cortex-A53 Linux SDK: common, apu)
  5. r5-enclave          (Cortex-R5F0 FreeRTOS SDK: common, firmware/rpu)
  6. ci/check_policy.sh  (post-build R5F0 ELF zero-heap symbol check)
  7. ci/check_lint.sh    (clang-format & clang-tidy when available)

Environment Variables:
  A53_SDK_DIR                 Path to installed A53 Linux SDK (default: \$HOME/.local/pqc-hsm-sdk/a53)
  R5_SDK_DIR                  Path to installed R5F0 FreeRTOS SDK (default: \$HOME/.local/pqc-hsm-sdk/r5)
  HSM_CI_REQUIRE_CLANG_TOOLS  Set to 1 to require clang-format and clang-tidy
EOF
}

log() {
    printf '[%s] %s\n' "${SCRIPT_NAME}" "$*" >&2
}

die() {
    printf '[%s] ERROR: %s\n' "${SCRIPT_NAME}" "$*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown argument: $1 (see --help)"
            ;;
    esac
done

export A53_SDK_DIR="${A53_SDK_DIR:-${HOME}/.local/pqc-hsm-sdk/a53}"
export R5_SDK_DIR="${R5_SDK_DIR:-${HOME}/.local/pqc-hsm-sdk/r5}"

if [[ ! -d "${A53_SDK_DIR}" ]]; then
    die "A53_SDK_DIR not found: '${A53_SDK_DIR}'. Install the A53 Linux SDK from artifacts/sdk/ first."
fi
if [[ ! -d "${R5_SDK_DIR}" ]]; then
    die "R5_SDK_DIR not found: '${R5_SDK_DIR}'. Install the R5F0 FreeRTOS SDK from artifacts/sdk/ first."
fi

# Locate bundled nativesdk cmake, ctest, and ninja directly inside the Yocto SDK
# without sourcing environment-setup-* so cross-compile variables never leak across presets.
SDK_TOOLS_BIN=""
for candidate in \
    "${A53_SDK_DIR}/sysroots/x86_64-pokysdk-linux/usr/bin" \
    "${R5_SDK_DIR}/sysroots/x86_64-pokysdk-linux/usr/bin" \
    "${R5_SDK_DIR}/sysroots/x86_64-oesdk-linux/usr/bin"; do
    if [[ -x "${candidate}/cmake" && -x "${candidate}/ctest" && -x "${candidate}/ninja" ]]; then
        SDK_TOOLS_BIN="${candidate}"
        break
    fi
done

if [[ -z "${SDK_TOOLS_BIN}" ]]; then
    die "Could not find executable cmake, ctest, and ninja in '${A53_SDK_DIR}/sysroots/x86_64-pokysdk-linux/usr/bin' or '${R5_SDK_DIR}/sysroots/x86_64-{pokysdk,oesdk}-linux/usr/bin'."
fi

SDK_CMAKE="${SDK_TOOLS_BIN}/cmake"
SDK_CTEST="${SDK_TOOLS_BIN}/ctest"
SDK_NINJA="${SDK_TOOLS_BIN}/ninja"

# Append (never prepend) SDK nativesdk usr/bin so host /usr/bin tools stay primary during host builds.
export PATH="${PATH}:${SDK_TOOLS_BIN}"

log "Using SDK build tools from ${SDK_TOOLS_BIN}"
log "  cmake: $("${SDK_CMAKE}" --version | head -n 1)"
log "  ninja: $("${SDK_NINJA}" --version)"

cd "${REPO_ROOT}"

log "Running pre-build policy checks..."
"${REPO_ROOT}/ci/check_policy.sh"

for preset in host-debug host-asan a53-linux r5-enclave; do
    cache_file="${REPO_ROOT}/build/${preset}/CMakeCache.txt"
    if [[ -f "${cache_file}" ]]; then
        cached_src="$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "${cache_file}" | head -n 1)"
        if [[ -n "${cached_src}" && "${cached_src}" != "${REPO_ROOT}" ]]; then
            log "Detected stale CMakeCache.txt from '${cached_src}'; resetting build/${preset}..."
            rm -rf "${REPO_ROOT}/build/${preset}"
        fi
    fi
    log "Configuring preset '${preset}'..."
    "${SDK_CMAKE}" --preset "${preset}" "-DCMAKE_MAKE_PROGRAM=${SDK_NINJA}"
    log "Building preset '${preset}'..."
    "${SDK_CMAKE}" --build --preset "${preset}"
done

for test_preset in host-debug host-asan; do
    log "Running host unit tests (${SDK_CTEST} --preset ${test_preset})..."
    "${SDK_CTEST}" --preset "${test_preset}" --output-on-failure
done

log "Running post-build policy checks (including R5F0 ELF zero-heap verification)..."
"${REPO_ROOT}/ci/check_policy.sh"

log "Running lint checks..."
"${REPO_ROOT}/ci/check_lint.sh"

log "All 4 presets built, host debug & ASan/UBSan tests passed, and policy/lint gates succeeded."
