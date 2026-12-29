#!/usr/bin/env bash
# Stage-by-stage Yocto BSP builder, portable artifact exporter, SDK installer,
# and multi-arch QEMU launcher/verifier for pqc-hsm-workspace (ZCU106).

set -euo pipefail

SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_NAME
readonly SCRIPT_VERSION="1.0.0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
WORKSPACE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly WORKSPACE_DIR

readonly MACHINE="zynqmp-zcu106-hsm-multidomain"
readonly DISTRO="zcu106-hsm"
readonly R5_MULTICONFIG="zynqmp-zcu106-hsm-multidomain-cortexr5-0-freertos"
readonly DEFAULT_IMAGE="zcu106-hsm-image"
readonly DEFAULT_DEV_IMAGE="zcu106-hsm-image-dev"
readonly DEFAULT_SDK_IMAGE="zcu106-hsm-image"

YOCTO_DIR="${YOCTO_DIR:-${WORKSPACE_DIR}/zynqmp-builder-yocto}"
YOCTO_URL="${YOCTO_URL:-https://github.com/wanahmadzainie/zynqmp-builder-yocto.git}"
YOCTO_REF="${YOCTO_REF:-master}"
ARTIFACTS_DIR="${ARTIFACTS_DIR:-${WORKSPACE_DIR}/artifacts}"
SDK_INSTALL_DIR="${SDK_INSTALL_DIR:-${WORKSPACE_DIR}/sdk}"
EXEC_MODE="${EXEC_MODE:-auto}"
CONTAINER_NAME="${YOCTO_CONTAINER_NAME:-zynqmp-zcu106-yocto}"
CONTAINER_USER="${YOCTO_CONTAINER_USER:-yocto}"
VERBOSE=0

CLEANUP_PATHS=()

cleanup() {
    local p
    if [[ ${#CLEANUP_PATHS[@]} -gt 0 ]]; then
        for p in "${CLEANUP_PATHS[@]}"; do
            if [[ -n "${p}" && "${p}" != "/" && -e "${p}" ]]; then
                rm -rf "${p}"
            fi
        done
    fi
}
trap cleanup EXIT

log() {
    printf '[%s] %s\n' "${SCRIPT_NAME}" "$*" >&2
}

debug() {
    if [[ "${VERBOSE}" -eq 1 ]]; then
        printf '[%s][debug] %s\n' "${SCRIPT_NAME}" "$*" >&2
    fi
}

die() {
    printf '[%s] ERROR: %s\n' "${SCRIPT_NAME}" "$*" >&2
    exit 1
}

require_cmd() {
    local cmd
    for cmd in "$@"; do
        command -v "${cmd}" >/dev/null 2>&1 || die "Required command not found: ${cmd}"
    done
}

usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [global-options] <stage> [stage-args...]

Stage-by-stage Yocto BSP, portable artifact export, SDK, and multi-arch QEMU
helper for pqc-hsm-workspace (${MACHINE}).

Global Options:
  -h, --help                  Show this help and exit
  -V, --version               Print script version and exit
  -v, --verbose               Enable verbose diagnostic logging
  --yocto-dir <path>          Override zynqmp-builder-yocto path
                              (default: ${WORKSPACE_DIR}/zynqmp-builder-yocto)
  --artifacts-dir <path>      Override artifacts export directory
                              (default: ${WORKSPACE_DIR}/artifacts)
  --exec-mode <mode>          Execution mode: auto | docker | local (default: auto)
  --native                    Shorthand for --exec-mode local
  --docker                    Shorthand for --exec-mode docker

Stages:
  status                      Show git state, Yocto checkout, and exported artifacts
  checkout [--update]         Clone zynqmp-builder-yocto on demand (alias: fetch)
  container [up|down|ps|shell]
                              Manage the Yocto Docker Compose container (default: up)
  layers                      Fetch pinned AMD EDF rel-v2026.1 upstream layers
  init                        Fetch layers if missing, then generate build/conf/* & dev keys
  gen-bsp [hw-description]    Run gen-machineconf + R5F0 Lopper domain isolation
  image [--dev|target|all]    Build A53 Linux image + R5F0 FreeRTOS firmware (alias: build)
                              default: zcu106-hsm-image; --dev: zcu106-hsm-image-dev
  sdk [--dev|image]           Build A53 Linux SDK + R5F0 FreeRTOS SDK (alias: build-sdks)
                              default: ${DEFAULT_SDK_IMAGE}; --dev: ${DEFAULT_DEV_IMAGE}
  check [args...]             Run Yocto layer & artifact checks (check-layers.sh)
  export                      Export portable SDKs, QEMU images/scripts,
                              BUILD_INFO.txt, and SHA256SUMS into artifacts/
  verify-artifacts            Validate artifacts/SHA256SUMS and print BUILD_INFO.txt
  install-sdks [dest-dir]     Install exported Linux & R5F0 SDKs (default: ./sdk)
  qemu [--dev|image] [args..] Launch interactive ZCU106 multi-arch QEMU
  verify [--dev|args...]      Run automated QEMU verification (alias: verify-qemu)
  all                         Run checkout -> container -> init -> image
                              -> sdk -> export -> verify-artifacts

Environment Overrides:
  YOCTO_DIR, YOCTO_URL, YOCTO_REF, ARTIFACTS_DIR, SDK_INSTALL_DIR, EXEC_MODE,
  HSM_R5_EARLY_BOOT, HSM_KEYDIR, ZCU106_HSM_KEYDIR, HSM_BOOTGEN_PSK,
  HSM_BOOTGEN_SSK, UBOOT_SIGN_KEYDIR, VERITY_SALT, HSM_R5_BOOTBIN_PKG,
  HSM_R5_FW_RECIPE, HSM_R5_FW_ELF
EOF
}

default_yocto_url() {
    printf '%s\n' "${YOCTO_URL}"
}

resolve_exec_mode() {
    case "${EXEC_MODE}" in
        docker|local)
            printf '%s\n' "${EXEC_MODE}"
            ;;
        auto)
            if [[ -f "/.dockerenv" ]] || ! command -v docker >/dev/null 2>&1; then
                printf '%s\n' "local"
            else
                printf '%s\n' "docker"
            fi
            ;;
        *)
            die "Invalid EXEC_MODE='${EXEC_MODE}' (expected: auto, docker, or local)"
            ;;
    esac
}

require_yocto_dir() {
    if [[ ! -d "${YOCTO_DIR}" || ! -d "${YOCTO_DIR}/scripts" ]]; then
        die "zynqmp-builder-yocto not found at '${YOCTO_DIR}'. Run '${SCRIPT_NAME} checkout' or set YOCTO_DIR."
    fi
}

docker_compose_cmd() {
    require_cmd docker
    (
        cd "${YOCTO_DIR}"
        HOST_UID="$(id -u)" HOST_GID="$(id -g)" docker compose "$@"
    )
}

ensure_container_running() {
    require_cmd docker
    local expected_src actual_src running
    expected_src="$(cd "${YOCTO_DIR}" && pwd -P)"
    running="$(docker inspect -f '{{.State.Running}}' "${CONTAINER_NAME}" 2>/dev/null || true)"
    actual_src="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/workdir"}}{{.Source}}{{end}}{{end}}' "${CONTAINER_NAME}" 2>/dev/null || true)"

    if [[ "${running}" != "true" ]]; then
        log "Container '${CONTAINER_NAME}' is not running; starting via docker compose..."
        docker_compose_cmd up -d --build
    elif [[ "${actual_src}" != "${expected_src}" ]]; then
        log "Container '${CONTAINER_NAME}' mounts '${actual_src}' instead of '${expected_src}'; recreating..."
        docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
        docker_compose_cmd up -d --build
    elif ! docker exec -u "${CONTAINER_USER}" "${CONTAINER_NAME}" test -d /workdir/scripts >/dev/null 2>&1; then
        log "Container '${CONTAINER_NAME}' has a stale /workdir mount; recreating..."
        docker_compose_cmd up -d --force-recreate
    fi
}

run_yocto_script() {
    local rel_script="$1"
    shift

    require_yocto_dir
    local mode
    mode="$(resolve_exec_mode)"
    debug "Running ${rel_script} $* (mode=${mode}, yocto_dir=${YOCTO_DIR})"

    if [[ "${mode}" == "docker" ]]; then
        ensure_container_running
        local -a docker_args=(exec)
        if [[ -t 0 && -t 1 ]]; then
            docker_args+=(-it)
        fi
        docker_args+=(-u "${CONTAINER_USER}")

        local var
        for var in \
            HSM_R5_EARLY_BOOT \
            HSM_KEYDIR \
            ZCU106_HSM_KEYDIR \
            HSM_BOOTGEN_PSK \
            HSM_BOOTGEN_SSK \
            UBOOT_SIGN_KEYDIR \
            VERITY_SALT \
            HSM_R5_BOOTBIN_PKG \
            HSM_R5_FW_RECIPE \
            HSM_R5_FW_ELF; do
            if [[ -n "${!var:-}" ]]; then
                # Pass -e VAR without =value so values stay out of process argv.
                docker_args+=(-e "${var}")
            fi
        done

        docker_args+=("${CONTAINER_NAME}" "/workdir/${rel_script}" "$@")
        docker "${docker_args[@]}"
    else
        local abs_script="${YOCTO_DIR}/${rel_script}"
        [[ -e "${abs_script}" ]] || die "Script not found: ${abs_script}"
        "${abs_script}" "$@"
    fi
}

run_yocto_python() {
    local rel_script="$1"
    shift

    require_yocto_dir
    local mode
    mode="$(resolve_exec_mode)"
    debug "Running python3 ${rel_script} $* (mode=${mode}, yocto_dir=${YOCTO_DIR})"

    if [[ "${mode}" == "docker" ]]; then
        ensure_container_running
        local -a docker_args=(exec)
        if [[ -t 0 && -t 1 ]]; then
            docker_args+=(-it)
        fi
        docker_args+=(-u "${CONTAINER_USER}")
        if [[ -n "${HSM_R5_EARLY_BOOT:-}" ]]; then
            docker_args+=(-e HSM_R5_EARLY_BOOT)
        fi
        docker_args+=("${CONTAINER_NAME}" python3 "/workdir/${rel_script}" "$@")
        docker "${docker_args[@]}"
    else
        require_cmd python3
        local abs_script="${YOCTO_DIR}/${rel_script}"
        [[ -f "${abs_script}" ]] || die "Script not found: ${abs_script}"
        python3 "${abs_script}" "$@"
    fi
}

stage_status() {
    local ws_branch ws_sha yocto_sha mode
    ws_branch="$(git -C "${WORKSPACE_DIR}" symbolic-ref --short HEAD 2>/dev/null || echo 'detached')"
    ws_sha="$(git -C "${WORKSPACE_DIR}" rev-parse --short HEAD 2>/dev/null || echo 'unborn')"
    mode="$(resolve_exec_mode)"

    printf 'Workspace:      %s (branch=%s, sha=%s)\n' "${WORKSPACE_DIR}" "${ws_branch}" "${ws_sha}"
    printf 'Execution Mode: %s (configured=%s)\n' "${mode}" "${EXEC_MODE}"

    if [[ -d "${YOCTO_DIR}/.git" ]]; then
        yocto_sha="$(git -C "${YOCTO_DIR}" describe --always --dirty 2>/dev/null || echo 'unknown')"
        printf 'Yocto Builder:  %s (%s)\n' "${YOCTO_DIR}" "${yocto_sha}"
    elif [[ -d "${YOCTO_DIR}" ]]; then
        printf 'Yocto Builder:  %s (present, non-git)\n' "${YOCTO_DIR}"
    else
        printf 'Yocto Builder:  %s (not cloned)\n' "${YOCTO_DIR}"
    fi

    if [[ -d "${ARTIFACTS_DIR}" ]]; then
        local sdk_count="0"
        local img_count="0"
        if [[ -d "${ARTIFACTS_DIR}/sdk" ]]; then
            sdk_count="$(find "${ARTIFACTS_DIR}/sdk" -maxdepth 1 -type f -name '*.sh' | wc -l | tr -d ' ')"
        fi
        if [[ -d "${ARTIFACTS_DIR}/qemu/images" ]]; then
            img_count="$(find "${ARTIFACTS_DIR}/qemu/images" -maxdepth 1 -type f ! -name '.gitkeep' | wc -l | tr -d ' ')"
        fi
        if [[ "${sdk_count}" -eq 0 && "${img_count}" -eq 0 && ! -f "${ARTIFACTS_DIR}/BUILD_INFO.txt" ]]; then
            printf 'Artifacts:      %s (empty; no exported outputs yet)\n' "${ARTIFACTS_DIR}"
        else
            printf 'Artifacts:      %s (sdk_installers=%s, qemu_image_files=%s)\n' "${ARTIFACTS_DIR}" "${sdk_count}" "${img_count}"
            if [[ -f "${ARTIFACTS_DIR}/BUILD_INFO.txt" ]]; then
                printf 'Build Info:     %s/BUILD_INFO.txt\n' "${ARTIFACTS_DIR}"
            fi
        fi
    else
        printf 'Artifacts:      %s (not exported)\n' "${ARTIFACTS_DIR}"
    fi
}

stage_checkout() {
    require_cmd git
    local do_update=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --update) do_update=1; shift ;;
            -h|--help)
                printf 'Usage: %s checkout [--update]\n' "${SCRIPT_NAME}"
                return 0
                ;;
            *) die "Unknown checkout option: $1" ;;
        esac
    done

    local url
    url="$(default_yocto_url)"

    if [[ -d "${YOCTO_DIR}/.git" ]]; then
        if [[ "${do_update}" -eq 1 ]]; then
            log "Updating ${YOCTO_DIR} (${YOCTO_REF})..."
            git -C "${YOCTO_DIR}" fetch --tags origin
            git -C "${YOCTO_DIR}" checkout "${YOCTO_REF}"
            git -C "${YOCTO_DIR}" pull --ff-only origin "${YOCTO_REF}"
        else
            log "zynqmp-builder-yocto already exists at ${YOCTO_DIR} (pass --update to pull)."
            git -C "${YOCTO_DIR}" status -sb
        fi
    elif [[ -e "${YOCTO_DIR}" ]]; then
        die "${YOCTO_DIR} exists but is not a git repository."
    else
        log "Cloning ${url} (${YOCTO_REF}) into ${YOCTO_DIR}..."
        git clone --branch "${YOCTO_REF}" "${url}" "${YOCTO_DIR}"
    fi
}

stage_container() {
    require_yocto_dir
    local action="${1:-up}"
    shift || true

    local mode
    mode="$(resolve_exec_mode)"
    if [[ "${mode}" != "docker" ]]; then
        log "EXEC_MODE resolved to '${mode}'; skipping Docker container management."
        return 0
    fi

    case "${action}" in
        up)
            log "Building and starting Yocto container '${CONTAINER_NAME}'..."
            docker_compose_cmd up -d --build "$@"
            ;;
        down)
            log "Stopping Yocto container '${CONTAINER_NAME}'..."
            docker_compose_cmd down "$@"
            ;;
        ps)
            docker_compose_cmd ps "$@"
            ;;
        shell)
            ensure_container_running
            docker exec -it -u "${CONTAINER_USER}" "${CONTAINER_NAME}" bash "$@"
            ;;
        *)
            die "Unknown container action '${action}' (expected: up, down, ps, shell)"
            ;;
    esac
}

stage_layers() {
    log "Setting up pinned AMD EDF rel-v2026.1 layers..."
    run_yocto_script "scripts/setup-layers.sh" "$@"
}

stage_init() {
    require_yocto_dir
    if [[ ! -f "${YOCTO_DIR}/layers/poky/oe-init-build-env" ]]; then
        log "Upstream Yocto layers not found under ${YOCTO_DIR}/layers; running setup-layers.sh first..."
        run_yocto_script "scripts/setup-layers.sh"
    fi
    log "Initializing BitBake configuration and local HSM signing keys..."
    run_yocto_script "scripts/init-build.sh" "$@"
}

stage_gen_bsp() {
    log "Generating SDT multiconfig BSP and R5F0 domain isolation..."
    run_yocto_script "scripts/gen-bsp.sh" "$@"
}

stage_image() {
    local target="${DEFAULT_IMAGE}"
    if [[ $# -gt 0 ]]; then
        case "$1" in
            --dev)
                target="${DEFAULT_DEV_IMAGE}"
                shift
                ;;
            --prod)
                target="${DEFAULT_IMAGE}"
                shift
                ;;
            -h|--help)
                printf 'Usage: %s image [--dev|--prod|all|<bitbake-target>]\n' "${SCRIPT_NAME}"
                return 0
                ;;
            *)
                target="$1"
                shift
                ;;
        esac
    fi

    if [[ "${target}" == "all" ]]; then
        log "Building dev image (${DEFAULT_DEV_IMAGE}), prod image (${DEFAULT_IMAGE}), and R5F0 firmware..."
        run_yocto_script "scripts/build.sh" "${DEFAULT_DEV_IMAGE}"
        run_yocto_script "scripts/build.sh" "${DEFAULT_IMAGE}"
    else
        log "Building target '${target}' and R5F0 FreeRTOS firmware..."
        run_yocto_script "scripts/build.sh" "${target}"
    fi
}

stage_sdk() {
    local image="${DEFAULT_SDK_IMAGE}"
    if [[ $# -gt 0 ]]; then
        case "$1" in
            --dev)
                image="${DEFAULT_DEV_IMAGE}"
                shift
                ;;
            --prod)
                image="${DEFAULT_SDK_IMAGE}"
                shift
                ;;
            -h|--help)
                printf 'Usage: %s sdk [--dev|--prod|<linux-image>]\n' "${SCRIPT_NAME}"
                return 0
                ;;
            *)
                image="$1"
                shift
                ;;
        esac
    fi
    log "Building A53 Linux SDK (${image}) and R5F0 FreeRTOS SDK..."
    run_yocto_script "scripts/build-sdks.sh" "${image}"
}

stage_check() {
    if [[ $# -eq 0 ]]; then
        log "Running quick layer and artifact verification..."
        run_yocto_script "scripts/check-layers.sh" --quick --require-artifacts
    else
        run_yocto_script "scripts/check-layers.sh" "$@"
    fi
}

copy_if_exists() {
    local src="$1"
    local dst="$2"
    if [[ -e "${src}" ]]; then
        cp -L "${src}" "${dst}"
        return 0
    fi
    return 1
}

copy_dir_if_exists() {
    local src="$1"
    local dst="$2"
    if [[ -d "${src}" ]]; then
        cp -aL "${src}" "${dst}"
        return 0
    fi
    return 1
}

cmd_export() {
    require_yocto_dir
    require_cmd sha256sum find sort xargs

    local deploy_a53_img="${YOCTO_DIR}/build/tmp/deploy/images/${MACHINE}"
    local deploy_a53_sdk="${YOCTO_DIR}/build/tmp/deploy/sdk"
    local deploy_r5_img="${YOCTO_DIR}/build/tmp-${R5_MULTICONFIG}/deploy/images/${MACHINE}"
    local deploy_r5_sdk="${YOCTO_DIR}/build/tmp-${R5_MULTICONFIG}/deploy/sdk"

    if [[ ! -d "${deploy_a53_img}" && ! -d "${deploy_a53_sdk}" && ! -d "${deploy_r5_sdk}" ]]; then
        die "No Yocto deploy directories found under ${YOCTO_DIR}/build. Run build / build-sdks first."
    fi

    if [[ -z "${ARTIFACTS_DIR}" || "${ARTIFACTS_DIR}" == "/" || "${ARTIFACTS_DIR}" == "${WORKSPACE_DIR}" ]]; then
        die "Refusing unsafe ARTIFACTS_DIR='${ARTIFACTS_DIR}'."
    fi

    # .gitkeep-safe cleanup so tracked empty directories remain intact
    mkdir -p "${ARTIFACTS_DIR}/sdk" "${ARTIFACTS_DIR}/qemu"
    find "${ARTIFACTS_DIR}/sdk"  -mindepth 1 -maxdepth 1 ! -name '.gitkeep' -exec rm -rf {} +
    find "${ARTIFACTS_DIR}/qemu" -mindepth 1 -maxdepth 1 ! -name '.gitkeep' -exec rm -rf {} +
    mkdir -p "${ARTIFACTS_DIR}/qemu/images" "${ARTIFACTS_DIR}/qemu/scripts"

    local exported_sdks=0
    local exported_images=0
    local exported_scripts=0
    local sdk_dir f

    # 1. Export A53 Linux & R5F0 FreeRTOS SDK installers + manifests
    shopt -s nullglob
    for sdk_dir in "${deploy_a53_sdk}" "${deploy_r5_sdk}"; do
        if [[ -d "${sdk_dir}" ]]; then
            for f in "${sdk_dir}"/*.sh "${sdk_dir}"/*.manifest; do
                cp -L "${f}" "${ARTIFACTS_DIR}/sdk/"
                if [[ "${f}" == *.sh ]]; then
                    chmod +x "${ARTIFACTS_DIR}/sdk/$(basename "${f}")"
                fi
                exported_sdks=$((exported_sdks + 1))
            done
        fi
    done
    shopt -u nullglob

    # 2. Export QEMU boot, kernel, DTB, PMU FW, rootfs, and qemuboot.conf files
    if [[ -d "${deploy_a53_img}" ]]; then
        local -a a53_files=(
            "boot.bin"
            "boot.bin.manifest.json"
            "boot.bin.ppk0-efuse.txt"
            "arm-trusted-firmware.elf"
            "arm-trusted-firmware.bin"
            "arm-trusted-firmware.ub"
            "fsbl-${MACHINE}.elf"
            "Image"
            "${MACHINE}-system.dtb"
            "pmu-firmware-${MACHINE}.elf"
            "pmu-rom.elf"
            "pmu-conf.bin"
        )
        for f in "${a53_files[@]}"; do
            if copy_if_exists "${deploy_a53_img}/${f}" "${ARTIFACTS_DIR}/qemu/images/${f}"; then
                exported_images=$((exported_images + 1))
            fi
        done

        local d
        for d in "devicetree" "qemu-hw-devicetrees"; do
            if copy_dir_if_exists "${deploy_a53_img}/${d}" "${ARTIFACTS_DIR}/qemu/images/${d}"; then
                exported_images=$((exported_images + 1))
            fi
        done

        local img suffix
        for img in "zcu106-hsm-image-dev" "zcu106-hsm-image"; do
            for suffix in \
                "rootfs.wic.qemu-sd" \
                "rootfs.wic.bmap" \
                "rootfs.image.ub" \
                "rootfs.qemuboot.conf" \
                "rootfs.manifest" \
                "rootfs.ext4.verity-info" \
                "rootfs.ext4.verity-params"; do
                local fname="${img}-${MACHINE}.${suffix}"
                if copy_if_exists "${deploy_a53_img}/${fname}" "${ARTIFACTS_DIR}/qemu/images/${fname}"; then
                    exported_images=$((exported_images + 1))
                    if [[ "${suffix}" == "rootfs.qemuboot.conf" && -f "${ARTIFACTS_DIR}/qemu/images/boot.bin" ]]; then
                        # Normalize portable qemuboot.conf kernel reference to exported boot.bin.
                        local qb_file="${ARTIFACTS_DIR}/qemu/images/${fname}"
                        local qb_tmp
                        qb_tmp="$(mktemp "${ARTIFACTS_DIR}/qemu/images/.qb.XXXXXX")"
                        CLEANUP_PATHS+=("${qb_tmp}")
                        sed -E 's|^qb_default_kernel = .*|qb_default_kernel = boot.bin|' "${qb_file}" > "${qb_tmp}"
                        mv -f "${qb_tmp}" "${qb_file}"
                    fi
                fi
            done
        done
    fi

    # 3. Export R5F0 FreeRTOS ELF firmware images
    if [[ -d "${deploy_r5_img}" ]]; then
        if copy_if_exists "${deploy_r5_img}/open-amp-xlnx-echo-freertos.elf" \
            "${ARTIFACTS_DIR}/qemu/images/open-amp-xlnx-echo-freertos.elf"; then
            exported_images=$((exported_images + 1))
        fi
        local r5_hello="${deploy_r5_img}/freertos-hello-world-${MACHINE}-${R5_MULTICONFIG}.elf"
        if copy_if_exists "${r5_hello}" "${ARTIFACTS_DIR}/qemu/images/freertos-hello-world-r5f0.elf"; then
            exported_images=$((exported_images + 1))
        fi
    fi

    # 4. Export QEMU helper scripts
    local s
    for s in "run-qemu.sh" "verify-qemu.py"; do
        if [[ -f "${YOCTO_DIR}/scripts/${s}" ]]; then
            cp -p "${YOCTO_DIR}/scripts/${s}" "${ARTIFACTS_DIR}/qemu/scripts/${s}"
            chmod +x "${ARTIFACTS_DIR}/qemu/scripts/${s}"
            exported_scripts=$((exported_scripts + 1))
        fi
    done

    if [[ "${exported_sdks}" -eq 0 && "${exported_images}" -eq 0 ]]; then
        die "No SDK or QEMU image artifacts were found to export."
    fi

    # 5. Write BUILD_INFO.txt atomically
    local export_ts ws_sha ws_branch yocto_sha yocto_desc info_tmp
    export_ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    ws_branch="$(git -C "${WORKSPACE_DIR}" symbolic-ref --short HEAD 2>/dev/null || echo 'detached')"
    ws_sha="$(git -C "${WORKSPACE_DIR}" rev-parse HEAD 2>/dev/null || echo 'unborn')"
    yocto_sha="$(git -C "${YOCTO_DIR}" rev-parse HEAD 2>/dev/null || echo 'unknown')"
    yocto_desc="$(git -C "${YOCTO_DIR}" describe --always --dirty 2>/dev/null || echo 'unknown')"

    info_tmp="$(mktemp "${ARTIFACTS_DIR}/.BUILD_INFO.XXXXXX")"
    CLEANUP_PATHS+=("${info_tmp}")
    {
        printf 'EXPORT_TIMESTAMP_UTC=%s\n' "${export_ts}"
        printf 'MACHINE=%s\n' "${MACHINE}"
        printf 'DISTRO=%s\n' "${DISTRO}"
        printf 'R5_MULTICONFIG=%s\n' "${R5_MULTICONFIG}"
        printf 'HSM_R5_EARLY_BOOT=%s\n' "${HSM_R5_EARLY_BOOT:-default(1)}"
        printf 'WORKSPACE_BRANCH=%s\n' "${ws_branch}"
        printf 'WORKSPACE_GIT_SHA=%s\n' "${ws_sha}"
        printf 'YOCTO_BUILDER_GIT_SHA=%s\n' "${yocto_sha}"
        printf 'YOCTO_BUILDER_DESCRIBE=%s\n' "${yocto_desc}"
        printf 'EXPORTED_SDK_FILES=%s\n' "${exported_sdks}"
        printf 'EXPORTED_QEMU_IMAGE_ITEMS=%s\n' "${exported_images}"
        printf 'EXPORTED_QEMU_SCRIPTS=%s\n' "${exported_scripts}"
        if [[ -d "${YOCTO_DIR}/layers" ]]; then
            printf '\n[LAYERS]\n'
            local layer_dir layer_name layer_sha
            while IFS= read -r -d '' layer_dir; do
                layer_name="$(basename "${layer_dir}")"
                if [[ -d "${layer_dir}/.git" ]]; then
                    layer_sha="$(git -C "${layer_dir}" rev-parse HEAD 2>/dev/null || echo 'unknown')"
                    printf '%s=%s\n' "${layer_name}" "${layer_sha}"
                fi
            done < <(find "${YOCTO_DIR}/layers" -mindepth 1 -maxdepth 1 -type d -print0 | LC_ALL=C sort -z)
        fi
    } > "${info_tmp}"
    mv -f "${info_tmp}" "${ARTIFACTS_DIR}/BUILD_INFO.txt"

    # 6. Generate SHA256SUMS excluding .gitkeep
    local sha_tmp
    sha_tmp="$(mktemp "${ARTIFACTS_DIR}/.SHA256SUMS.XXXXXX")"
    CLEANUP_PATHS+=("${sha_tmp}")
    (
        cd "${ARTIFACTS_DIR}"
        find sdk qemu -type f ! -name '.gitkeep' -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum > "${sha_tmp}"
    )
    mv -f "${sha_tmp}" "${ARTIFACTS_DIR}/SHA256SUMS"

    log "Exported artifacts to ${ARTIFACTS_DIR} (sdk=${exported_sdks}, qemu_items=${exported_images}, scripts=${exported_scripts})."
}

stage_verify_artifacts() {
    require_cmd sha256sum
    [[ -f "${ARTIFACTS_DIR}/SHA256SUMS" ]] || die "Missing ${ARTIFACTS_DIR}/SHA256SUMS. Run '${SCRIPT_NAME} export' first."
    [[ -f "${ARTIFACTS_DIR}/BUILD_INFO.txt" ]] || die "Missing ${ARTIFACTS_DIR}/BUILD_INFO.txt."

    log "Verifying SHA-256 checksums in ${ARTIFACTS_DIR}..."
    (
        cd "${ARTIFACTS_DIR}"
        sha256sum -c SHA256SUMS
    )
    printf '\n--- %s/BUILD_INFO.txt ---\n' "${ARTIFACTS_DIR}"
    cat "${ARTIFACTS_DIR}/BUILD_INFO.txt"
}

find_first_file() {
    local search_dir="$1"
    local pattern="$2"
    [[ -d "${search_dir}" ]] || return 1
    local match
    match="$(find "${search_dir}" -maxdepth 1 \( -type f -o -type l \) -name "${pattern}" 2>/dev/null | LC_ALL=C sort | head -n 1 || true)"
    if [[ -n "${match}" ]]; then
        printf '%s\n' "${match}"
        return 0
    fi
    return 1
}

stage_install_sdks() {
    local dest="${1:-${SDK_INSTALL_DIR}}"
    local linux_sdk=""
    local r5_sdk=""

    linux_sdk="$(find_first_file "${ARTIFACTS_DIR}/sdk" '*glibc*toolchain*.sh' || true)"
    if [[ -z "${linux_sdk}" ]]; then
        linux_sdk="$(find_first_file "${YOCTO_DIR}/build/tmp/deploy/sdk" '*glibc*toolchain*.sh' || true)"
    fi

    r5_sdk="$(find_first_file "${ARTIFACTS_DIR}/sdk" '*r5-freertos*toolchain*.sh' || true)"
    if [[ -z "${r5_sdk}" ]]; then
        r5_sdk="$(find_first_file "${YOCTO_DIR}/build/tmp-${R5_MULTICONFIG}/deploy/sdk" '*r5-freertos*toolchain*.sh' || true)"
    fi

    if [[ -z "${linux_sdk}" && -z "${r5_sdk}" ]]; then
        die "No SDK installers found in ${ARTIFACTS_DIR}/sdk or ${YOCTO_DIR}/build. Run 'build-sdks' and 'export' first."
    fi

    mkdir -p "${dest}"

    if [[ -n "${linux_sdk}" ]]; then
        log "Installing A53 Linux SDK (${linux_sdk}) -> ${dest}/linux ..."
        mkdir -p "${dest}/linux"
        bash "${linux_sdk}" -y -d "${dest}/linux"
    else
        log "Warning: A53 Linux SDK installer not found; skipping."
    fi

    if [[ -n "${r5_sdk}" ]]; then
        log "Installing R5F0 FreeRTOS SDK (${r5_sdk}) -> ${dest}/freertos-r5 ..."
        mkdir -p "${dest}/freertos-r5"
        bash "${r5_sdk}" -y -d "${dest}/freertos-r5"
    else
        log "Warning: R5F0 FreeRTOS SDK installer not found; skipping."
    fi

    log "SDK installation complete:"
    [[ -d "${dest}/linux" ]] && printf '  A53 Linux:     source %s/linux/environment-setup-cortexa72-cortexa53-poky-linux\n' "${dest}"
    [[ -d "${dest}/freertos-r5" ]] && printf '  R5F0 FreeRTOS: source %s/freertos-r5/environment-setup-cortexr5-vfpv3d16-xilinx-eabi\n' "${dest}"
}

detect_built_qemu_image() {
    local deploy_img="${YOCTO_DIR}/build/tmp/deploy/images/${MACHINE}"
    if [[ -e "${deploy_img}/${DEFAULT_IMAGE}-${MACHINE}.rootfs.wic.qemu-sd" ]]; then
        printf '%s\n' "${DEFAULT_IMAGE}"
    elif [[ -e "${deploy_img}/${DEFAULT_DEV_IMAGE}-${MACHINE}.rootfs.wic.qemu-sd" ]]; then
        printf '%s\n' "${DEFAULT_DEV_IMAGE}"
    else
        printf '%s\n' "${DEFAULT_IMAGE}"
    fi
}

stage_qemu() {
    local image=""
    if [[ $# -gt 0 ]]; then
        case "$1" in
            --dev)
                image="${DEFAULT_DEV_IMAGE}"
                shift
                ;;
            --prod)
                image="${DEFAULT_IMAGE}"
                shift
                ;;
            -*)
                image="$(detect_built_qemu_image)"
                ;;
            *)
                image="$1"
                shift
                ;;
        esac
    else
        image="$(detect_built_qemu_image)"
    fi
    log "Launching ZCU106 multi-arch QEMU (${image})..."
    run_yocto_script "scripts/run-qemu.sh" "${image}" "$@"
}

stage_verify() {
    local -a args=()
    local has_target=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dev)
                args+=("${DEFAULT_DEV_IMAGE}")
                has_target=1
                shift
                ;;
            --prod)
                args+=("${DEFAULT_IMAGE}")
                has_target=1
                shift
                ;;
            --all|--negative-tamper)
                args+=("$1")
                has_target=1
                shift
                ;;
            zcu106-hsm-image|zcu106-hsm-image-dev)
                args+=("$1")
                has_target=1
                shift
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done

    if [[ "${has_target}" -eq 0 ]]; then
        args+=("$(detect_built_qemu_image)")
    fi

    log "Running automated multi-arch QEMU verification (${args[*]})..."
    run_yocto_python "scripts/verify-qemu.py" "${args[@]}"
}

stage_all() {
    stage_checkout
    if [[ "$(resolve_exec_mode)" == "docker" ]]; then
        stage_container up
    fi
    stage_init
    stage_image "${DEFAULT_IMAGE}"
    stage_sdk "${DEFAULT_SDK_IMAGE}"
    cmd_export
    stage_verify_artifacts
}

main() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                usage
                exit 0
                ;;
            -V|--version)
                printf '%s %s\n' "${SCRIPT_NAME}" "${SCRIPT_VERSION}"
                exit 0
                ;;
            -v|--verbose)
                VERBOSE=1
                shift
                ;;
            --yocto-dir)
                [[ $# -ge 2 ]] || die "--yocto-dir requires a path argument"
                YOCTO_DIR="$2"
                shift 2
                ;;
            --artifacts-dir)
                [[ $# -ge 2 ]] || die "--artifacts-dir requires a path argument"
                ARTIFACTS_DIR="$2"
                shift 2
                ;;
            --exec-mode)
                [[ $# -ge 2 ]] || die "--exec-mode requires an argument (auto|docker|local)"
                EXEC_MODE="$2"
                shift 2
                ;;
            --native)
                EXEC_MODE="local"
                shift
                ;;
            --docker)
                EXEC_MODE="docker"
                shift
                ;;
            --)
                shift
                break
                ;;
            -*)
                die "Unknown global option: $1 (see --help)"
                ;;
            *)
                break
                ;;
        esac
    done

    if [[ $# -eq 0 ]]; then
        usage >&2
        exit 1
    fi

    local stage="$1"
    shift

    case "${stage}" in
        status)             stage_status "$@" ;;
        checkout|fetch)     stage_checkout "$@" ;;
        container)          stage_container "$@" ;;
        layers)             stage_layers "$@" ;;
        init)               stage_init "$@" ;;
        gen-bsp)            stage_gen_bsp "$@" ;;
        image|build)        stage_image "$@" ;;
        sdk|build-sdks)     stage_sdk "$@" ;;
        check)              stage_check "$@" ;;
        export)             cmd_export "$@" ;;
        verify-artifacts)   stage_verify_artifacts "$@" ;;
        install-sdks)       stage_install_sdks "$@" ;;
        qemu)               stage_qemu "$@" ;;
        verify|verify-qemu) stage_verify "$@" ;;
        all)                stage_all "$@" ;;
        *)                  die "Unknown stage '${stage}' (run '${SCRIPT_NAME} --help' for usage)" ;;
    esac
}

main "$@"
