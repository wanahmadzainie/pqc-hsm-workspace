# SPDX-License-Identifier: LicenseRef-Proprietary
add_executable(test_abi_layout_c
    unit/test_abi_layout.c
)
target_link_libraries(test_abi_layout_c PRIVATE hsm_common)
hsm_apply_hardening(test_abi_layout_c)
add_test(NAME test_abi_layout_c COMMAND test_abi_layout_c)

add_executable(test_abi_layout_cpp
    unit/test_abi_layout.cpp
)
target_link_libraries(test_abi_layout_cpp PRIVATE hsm_common)
hsm_apply_hardening(test_abi_layout_cpp)
add_test(NAME test_abi_layout_cpp COMMAND test_abi_layout_cpp)
