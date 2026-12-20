cmake_minimum_required(VERSION 3.22)

project(pqc_hsm_workspace
    VERSION 0.1.0
    DESCRIPTION "Post-Quantum Cryptography HSM for AMD Zynq UltraScale+ MPSoC"
    LANGUAGES C CXX
)

option(HSM_BUILD_ENCLAVE "Build Cortex-R5F0 FreeRTOS enclave targets" OFF)
option(HSM_BUILD_LINUX   "Build Cortex-A53 untrusted relay targets" OFF)
option(HSM_BUILD_CLIENT  "Build Host PC RPC/PKCS#11/CLI targets" OFF)
option(HSM_BUILD_TESTS   "Build unit ABI and host verification suites" OFF)
option(HSM_QEMU_SIM_ALLOWED "Permit QEMU simulated DRK/QSPI/RTC drivers (MUST be OFF in prod)" OFF)
option(HSM_ALLOW_SOFT_PIV "Permit CI soft-token PIV mock (MUST be OFF in release)" OFF)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS OFF)

include(cmake/hardening.cmake)

if(CMAKE_BUILD_TYPE STREQUAL "Release" AND HSM_QEMU_SIM_ALLOWED)
    message(FATAL_ERROR "Security violation: HSM_QEMU_SIM_ALLOWED cannot be enabled on Release builds")
endif()

# Subdirectories are wired incrementally as M1-M6 modules are implemented.
