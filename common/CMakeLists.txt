# SPDX-License-Identifier: LicenseRef-Proprietary
add_library(hsm_common STATIC
    abi/abi_check.c
    util/ct_mem.c
)

target_include_directories(hsm_common
    PUBLIC
        "${CMAKE_SOURCE_DIR}/include"
        "${CMAKE_CURRENT_SOURCE_DIR}"
)

hsm_apply_hardening(hsm_common)
