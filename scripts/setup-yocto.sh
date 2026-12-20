#!/usr/bin/env bash
set -euo pipefail

# Clone or update the separate Yocto/BSP builder repository into ./zynqmp-builder-yocto
# (gitignored by pqc-hsm-workspace).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
YOCTO_DIR="${REPO_ROOT}/zynqmp-builder-yocto"
YOCTO_URL="${YOCTO_URL:-git@github.com:wanahmadzainie/zynqmp-builder-yocto.git}"
YOCTO_BRANCH="${YOCTO_BRANCH:-master}"

if [ -d "${YOCTO_DIR}/.git" ]; then
    echo "Updating existing ${YOCTO_DIR}..."
    git -C "${YOCTO_DIR}" status -sb
else
    echo "Cloning ${YOCTO_URL} (${YOCTO_BRANCH}) into ${YOCTO_DIR}..."
    git clone --branch "${YOCTO_BRANCH}" "${YOCTO_URL}" "${YOCTO_DIR}"
fi

if [ "${1:-}" = "--with-layers" ]; then
    "${YOCTO_DIR}/scripts/setup-layers.sh"
fi
