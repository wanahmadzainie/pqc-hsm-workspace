# SPDX-License-Identifier: LicenseRef-Proprietary
# CMake cross-compilation toolchain for Cortex-A53 Linux (Yocto aarch64 SDK).

if(NOT DEFINED ENV{A53_SDK_DIR} OR "$ENV{A53_SDK_DIR}" STREQUAL "")
    message(FATAL_ERROR
        "A53_SDK_DIR environment variable is not set.\n"
        "Install the A53 Linux SDK from artifacts/sdk/ and export:\n"
        "  export A53_SDK_DIR=\"$HOME/.local/pqc-hsm-sdk/a53\""
    )
endif()

set(_a53_sdk "$ENV{A53_SDK_DIR}")
set(_a53_bin "${_a53_sdk}/sysroots/x86_64-pokysdk-linux/usr/bin/aarch64-poky-linux")
set(_a53_sysroot "${_a53_sdk}/sysroots/cortexa72-cortexa53-poky-linux")

if(NOT IS_DIRECTORY "${_a53_sysroot}")
    message(FATAL_ERROR "Invalid A53_SDK_DIR='${_a53_sdk}': missing target sysroot '${_a53_sysroot}'")
endif()
if(NOT EXISTS "${_a53_bin}/aarch64-poky-linux-gcc")
    message(FATAL_ERROR "Invalid A53_SDK_DIR='${_a53_sdk}': missing compiler '${_a53_bin}/aarch64-poky-linux-gcc'")
endif()
if(NOT EXISTS "${_a53_bin}/aarch64-poky-linux-g++")
    message(FATAL_ERROR "Invalid A53_SDK_DIR='${_a53_sdk}': missing compiler '${_a53_bin}/aarch64-poky-linux-g++'")
endif()

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(CMAKE_C_COMPILER "${_a53_bin}/aarch64-poky-linux-gcc")
set(CMAKE_CXX_COMPILER "${_a53_bin}/aarch64-poky-linux-g++")
set(CMAKE_AR "${_a53_bin}/aarch64-poky-linux-ar" CACHE FILEPATH "AArch64 archiver")
set(CMAKE_RANLIB "${_a53_bin}/aarch64-poky-linux-ranlib" CACHE FILEPATH "AArch64 ranlib")
set(CMAKE_STRIP "${_a53_bin}/aarch64-poky-linux-strip" CACHE FILEPATH "AArch64 strip")

set(CMAKE_SYSROOT "${_a53_sysroot}")

set(_a53_cpu_flags "-mcpu=cortex-a72.cortex-a53+crc -mbranch-protection=standard")
set(CMAKE_C_FLAGS_INIT "${_a53_cpu_flags}")
set(CMAKE_CXX_FLAGS_INIT "${_a53_cpu_flags}")

set(CMAKE_FIND_ROOT_PATH "${_a53_sysroot}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
