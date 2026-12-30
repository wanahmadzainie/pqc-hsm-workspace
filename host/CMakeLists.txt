# SPDX-License-Identifier: LicenseRef-Proprietary
add_executable(hsm_cli_smoke
    cli/main.cpp
)

target_link_libraries(hsm_cli_smoke PRIVATE hsm_common)

hsm_apply_hardening(hsm_cli_smoke)
