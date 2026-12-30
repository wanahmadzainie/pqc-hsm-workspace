#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-Proprietary
# Enforce HSM coding-style, header hygiene, C/C++ safety, and R5F0 enclave policies.

set -euo pipefail

SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_NAME
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly REPO_ROOT

FAILURES=0

log() {
    printf '[%s] %s\n' "${SCRIPT_NAME}" "$*" >&2
}

fail() {
    printf '[%s] FAIL: %s\n' "${SCRIPT_NAME}" "$*" >&2
    FAILURES=$((FAILURES + 1))
}

usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [-h|--help]

Runs HSM repository policy checks:
  1. LF-only line endings (zero CRLF) across text, source, CMake, script, hook, and config files
  2. SPDX-License-Identifier header within first 5 lines of all C/C++ source & header files
  3. Strict lowercase_snake_case filenames under include/, common/, firmware/, apu/, host/, tests/
  4. Header guard (#ifndef/#define HSM_*_H) and extern "C" hygiene under include/hsm/
  5. Zero banned unsafe C APIs (strcpy, strcat, sprintf, vsprintf, gets)
  6. R5F0 enclave rules: C11-only (no C++ files), zero heap calls, and zero heap ELF symbols
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf '[%s] ERROR: Unknown argument: %s\n' "${SCRIPT_NAME}" "$1" >&2
            exit 1
            ;;
    esac
done

cd "${REPO_ROOT}"

# Collect scoped directories that exist
POLICY_DIRS=()
for d in include common firmware apu host tests cmake ci .githooks; do
    if [[ -d "${d}" ]]; then
        POLICY_DIRS+=("${d}")
    fi
done

SOURCE_DIRS=()
for d in include common firmware apu host tests; do
    if [[ -d "${d}" ]]; then
        SOURCE_DIRS+=("${d}")
    fi
done

HEADER_DIRS=()
for d in include common firmware apu host; do
    if [[ -d "${d}" ]]; then
        HEADER_DIRS+=("${d}")
    fi
done

# 1. LF-only check across scoped dirs and root config/build/doc files
log "Checking LF-only line endings..."
ROOT_TEXT_FILES=(
    .clang-format
    .clang-tidy
    .editorconfig
    .gitattributes
    .gitignore
    CMakeLists.txt
    CMakePresets.json
    CONTRIBUTING.md
    README.md
)
for f in "${ROOT_TEXT_FILES[@]}"; do
    if [[ -f "${f}" ]] && LC_ALL=C grep -q $'\r' "${f}"; then
        fail "CRLF line ending detected: ${f}"
    fi
done

if [[ ${#POLICY_DIRS[@]} -gt 0 ]]; then
    while IFS= read -r -d '' f; do
        if LC_ALL=C grep -q $'\r' "${f}"; then
            fail "CRLF line ending detected: ${f}"
        fi
    done < <(find "${POLICY_DIRS[@]}" -type f ! -name '*.bin' ! -name '*.elf' ! -name '*.a' ! -name '*.o' -print0 | LC_ALL=C sort -z)
fi

# 2. SPDX header check + 5. Banned unsafe C APIs across all C/C++ files
log "Checking SPDX headers and banned unsafe C APIs..."
BANNED_RE='(^|[^[:alnum:]_])(strcpy|strcat|sprintf|vsprintf|gets)[[:space:]]*\('

if [[ ${#SOURCE_DIRS[@]} -gt 0 ]]; then
    while IFS= read -r -d '' f; do
        if ! grep -q 'SPDX-License-Identifier:' < <(head -n 5 "${f}"); then
            fail "Missing SPDX-License-Identifier in first 5 lines: ${f}"
        fi
        if grep -nE "${BANNED_RE}" "${f}" >/dev/null 2>&1; then
            local_hits="$(grep -nE "${BANNED_RE}" "${f}" | tr '\n' '; ')"
            fail "Banned unsafe C API in ${f}: ${local_hits}"
        fi
    done < <(find "${SOURCE_DIRS[@]}" -type f \( -name '*.c' -o -name '*.h' -o -name '*.cpp' -o -name '*.hpp' \) -print0 | LC_ALL=C sort -z)
fi

# Also enforce SPDX on CMake build files, ci scripts, and shared git hooks (matches CONTRIBUTING.md)
while IFS= read -r -d '' f; do
    if ! grep -q 'SPDX-License-Identifier:' < <(head -n 5 "${f}"); then
        fail "Missing SPDX-License-Identifier in first 5 lines: ${f}"
    fi
done < <(find CMakeLists.txt cmake ci .githooks include common firmware apu host tests \
    -type f \( -name 'CMakeLists.txt' -o -name '*.cmake' -o -path 'ci/*.sh' -o -path '.githooks/*' \) \
    -print0 2>/dev/null | LC_ALL=C sort -z)

# 3. Strict lowercase_snake_case filenames under source directories
log "Checking lowercase_snake_case filenames..."
if [[ ${#SOURCE_DIRS[@]} -gt 0 ]]; then
    while IFS= read -r -d '' f; do
        base="$(basename "${f}")"
        if [[ "${base}" == "CMakeLists.txt" || "${base}" == ".gitkeep" ]]; then
            continue
        fi
        if [[ ! "${base}" =~ ^[a-z0-9_]+(\.[a-z0-9_]+)*$ ]]; then
            fail "Filename is not strict lowercase_snake_case: ${f}"
        fi
    done < <(find "${SOURCE_DIRS[@]}" -type f -print0 | LC_ALL=C sort -z)
fi

# 4. Header guard and extern "C" hygiene
log "Checking header include guards and extern \"C\" wrappers..."
if [[ ${#HEADER_DIRS[@]} -gt 0 ]]; then
    while IFS= read -r -d '' f; do
        guard="$(sed -nE 's/^[[:space:]]*#ifndef[[:space:]]+(HSM_[A-Z0-9_]+_H)[[:space:]]*$/\1/p; T; q' "${f}")"
        if [[ -z "${guard}" ]]; then
            fail "Missing '#ifndef HSM_*_H' include guard: ${f}"
        elif ! grep -qE "^[[:space:]]*#define[[:space:]]+${guard}([[:space:]]|\$)" "${f}"; then
            fail "Mismatched '#define ${guard}' include guard: ${f}"
        fi
    done < <(find "${HEADER_DIRS[@]}" -type f -name '*.h' -print0 | LC_ALL=C sort -z)
fi

if [[ -d "include/hsm" ]]; then
    while IFS= read -r -d '' f; do
        if ! grep -q '#ifdef __cplusplus' "${f}" || ! grep -q 'extern "C"' "${f}"; then
            fail "ABI header missing '#ifdef __cplusplus' / 'extern \"C\"' guard: ${f}"
        fi
    done < <(find include/hsm -type f -name '*.h' -print0 | LC_ALL=C sort -z)
fi

# 6. R5F0 enclave rules (firmware/rpu/)
log "Checking R5F0 enclave C11-only and zero-heap policies..."
if [[ -d "firmware/rpu" ]]; then
    while IFS= read -r -d '' f; do
        fail "C++ file forbidden in R5F0 enclave (firmware/rpu/): ${f}"
    done < <(find firmware/rpu -type f \( -name '*.cpp' -o -name '*.hpp' -o -name '*.cc' \) -print0 | LC_ALL=C sort -z)

    HEAP_CALL_RE='(^|[^[:alnum:]_])(malloc|calloc|realloc|free)[[:space:]]*\('
    while IFS= read -r -d '' f; do
        if grep -nE "${HEAP_CALL_RE}" "${f}" >/dev/null 2>&1; then
            heap_hits="$(grep -nE "${HEAP_CALL_RE}" "${f}" | tr '\n' '; ')"
            fail "Dynamic heap call forbidden in firmware/rpu/ (${f}): ${heap_hits}"
        fi
    done < <(find firmware/rpu -type f \( -name '*.c' -o -name '*.h' \) -print0 | LC_ALL=C sort -z)
fi

R5_SMOKE_ELF="build/r5-enclave/firmware/rpu/hsm_r5_smoke.elf"
if [[ -f "${R5_SMOKE_ELF}" ]]; then
    R5_SDK_DIR="${R5_SDK_DIR:-${HOME}/.local/pqc-hsm-sdk/r5}"
    R5_NM=""
    for candidate in \
        "${R5_SDK_DIR}/sysroots/x86_64-oesdk-linux/usr/bin/arm-xilinx-eabi/arm-xilinx-eabi-nm" \
        "${R5_SDK_DIR}/sysroots/x86_64-pokysdk-linux/usr/bin/arm-xilinx-eabi/arm-xilinx-eabi-nm"; do
        if [[ -x "${candidate}" ]]; then
            R5_NM="${candidate}"
            break
        fi
    done
    if [[ -z "${R5_NM}" ]] && command -v arm-xilinx-eabi-nm >/dev/null 2>&1; then
        R5_NM="$(command -v arm-xilinx-eabi-nm)"
    fi

    if [[ -z "${R5_NM}" ]]; then
        fail "Found ${R5_SMOKE_ELF} but arm-xilinx-eabi-nm could not be located (set R5_SDK_DIR)."
    else
        log "Checking ${R5_SMOKE_ELF} for strong defined/undefined heap symbols..."
        HEAP_SYM_RE='^[[:xdigit:] ]*[TtDdBbRrGgSsUu][[:space:]]+(malloc|calloc|realloc|free|_malloc_r|_free_r|_calloc_r|_realloc_r|_Znwj|_Znaj|_ZdlPv|_ZdaPv)$'
        if sym_hits="$("${R5_NM}" --no-sort "${R5_SMOKE_ELF}" | grep -E "${HEAP_SYM_RE}" || true)" && [[ -n "${sym_hits}" ]]; then
            fail "Heap symbols detected in ${R5_SMOKE_ELF}: $(printf '%s' "${sym_hits}" | tr '\n' '; ')"
        else
            log "Zero heap symbols verified in ${R5_SMOKE_ELF}."
        fi
    fi
fi

if [[ "${FAILURES}" -gt 0 ]]; then
    log "Policy check FAILED with ${FAILURES} violation(s)."
    exit 1
fi

log "All policy checks PASSED."
