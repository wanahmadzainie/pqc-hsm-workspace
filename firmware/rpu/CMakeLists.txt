# SPDX-License-Identifier: LicenseRef-Proprietary
add_executable(hsm_r5_smoke.elf
    app/main.c
)

target_link_libraries(hsm_r5_smoke.elf PRIVATE hsm_common)
target_link_options(hsm_r5_smoke.elf PRIVATE --specs=nosys.specs)

hsm_apply_hardening(hsm_r5_smoke.elf)
