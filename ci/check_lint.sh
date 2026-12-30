#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-Proprietary
# Run clang-format and clang-tidy checks across workspace C/C++ files.

set -euo pipefail

SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_NAME
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly REPO_ROOT

REQUIRE_TOOLS="${HSM_CI_REQUIRE_CLANG_TOOLS:-0}"
COMPILE_DB_DIR="${HSM_CLANG_TIDY_BUILD_DIR:-build/host-debug}"

log() {
    printf '[%s] %s\n' "${SCRIPT_NAME}" "$*" >&2
}

die() {
    printf '[%s] ERROR: %s\n' "${SCRIPT_NAME}" "$*" >&2
    exit 1
}

usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [-h|--help]

Runs formatting and static-analysis checks when installed:
  - clang-format --dry-run --Werror on all C/C++ source and header files
  - clang-tidy -p ${COMPILE_DB_DIR} on Host/common C/C++ translation units

Environment Variables:
  HSM_CI_REQUIRE_CLANG_TOOLS=1  Fail instead of printing [SKIP] if clang-format or
                                clang-tidy is missing
EOF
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

cd "${REPO_ROOT}"

# 1. clang-format check across all C/C++ source and header files
ALL_CPP_FILES=()
for d in include common firmware apu host tests; do
    if [[ -d "${d}" ]]; then
        while IFS= read -r -d '' f; do
            ALL_CPP_FILES+=("${f}")
        done < <(find "${d}" -type f \( -name '*.c' -o -name '*.h' -o -name '*.cpp' -o -name '*.hpp' \) -print0 | LC_ALL=C sort -z)
    fi
done

if command -v clang-format >/dev/null 2>&1; then
    if [[ ${#ALL_CPP_FILES[@]} -gt 0 ]]; then
        log "Running clang-format --dry-run --Werror on ${#ALL_CPP_FILES[@]} file(s)..."
        clang-format --dry-run --Werror "${ALL_CPP_FILES[@]}"
        log "clang-format: PASS"
    fi
else
    if [[ "${REQUIRE_TOOLS}" == "1" ]]; then
        die "clang-format not found (HSM_CI_REQUIRE_CLANG_TOOLS=1). Install clang-format (e.g., apt install clang-format) or run inside a CI container with LLVM tools."
    fi
    log "[SKIP] clang-format not installed (set HSM_CI_REQUIRE_CLANG_TOOLS=1 to require)."
fi

# 2. clang-tidy check on Host/common C/C++ translation units
HOST_TUS=()
for d in common host tests/unit; do
    if [[ -d "${d}" ]]; then
        while IFS= read -r -d '' f; do
            HOST_TUS+=("${f}")
        done < <(find "${d}" -type f \( -name '*.c' -o -name '*.cpp' \) -print0 | LC_ALL=C sort -z)
    fi
done

if command -v clang-tidy >/dev/null 2>&1; then
    if [[ ! -f "${COMPILE_DB_DIR}/compile_commands.json" ]]; then
        die "Missing ${COMPILE_DB_DIR}/compile_commands.json; configure 'host-debug' first."
    fi
    if [[ ${#HOST_TUS[@]} -gt 0 ]]; then
        log "Running clang-tidy -p ${COMPILE_DB_DIR} on ${#HOST_TUS[@]} translation unit(s)..."
        clang-tidy -p "${COMPILE_DB_DIR}" "${HOST_TUS[@]}"
        log "clang-tidy: PASS"
    fi
else
    if [[ "${REQUIRE_TOOLS}" == "1" ]]; then
        die "clang-tidy not found (HSM_CI_REQUIRE_CLANG_TOOLS=1). Install clang-tidy (e.g., apt install clang-tidy) or run inside a CI container with LLVM tools."
    fi
    log "[SKIP] clang-tidy not installed (set HSM_CI_REQUIRE_CLANG_TOOLS=1 to require)."
fi
