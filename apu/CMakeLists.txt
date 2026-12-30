# SPDX-License-Identifier: LicenseRef-Proprietary
add_executable(hsm_ringd_smoke
    ringd/main.cpp
)

target_link_libraries(hsm_ringd_smoke PRIVATE hsm_common)

hsm_apply_hardening(hsm_ringd_smoke)
