# SPDX-License-Identifier: LicenseRef-Proprietary
# CMake cross-compilation toolchain for lockstep Cortex-R5F0 FreeRTOS (arm-xilinx-eabi SDK).

if(NOT DEFINED ENV{R5_SDK_DIR} OR "$ENV{R5_SDK_DIR}" STREQUAL "")
    message(FATAL_ERROR
        "R5_SDK_DIR environment variable is not set.\n"
        "Install the R5F0 FreeRTOS SDK from artifacts/sdk/ and export:\n"
        "  export R5_SDK_DIR=\"$HOME/.local/pqc-hsm-sdk/r5\""
    )
endif()

set(_r5_sdk "$ENV{R5_SDK_DIR}")
set(_r5_bin "${_r5_sdk}/sysroots/x86_64-oesdk-linux/usr/bin/arm-xilinx-eabi")
set(_r5_sysroot "${_r5_sdk}/sysroots/cortexr5-vfpv3d16-xilinx-eabi")

if(NOT IS_DIRECTORY "${_r5_sysroot}")
    message(FATAL_ERROR "Invalid R5_SDK_DIR='${_r5_sdk}': missing target sysroot '${_r5_sysroot}'")
endif()
if(NOT EXISTS "${_r5_bin}/arm-xilinx-eabi-gcc")
    message(FATAL_ERROR "Invalid R5_SDK_DIR='${_r5_sdk}': missing compiler '${_r5_bin}/arm-xilinx-eabi-gcc'")
endif()

set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR arm)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(CMAKE_C_COMPILER "${_r5_bin}/arm-xilinx-eabi-gcc")
if(EXISTS "${_r5_bin}/arm-xilinx-eabi-g++")
    set(CMAKE_CXX_COMPILER "${_r5_bin}/arm-xilinx-eabi-g++")
endif()
set(CMAKE_AR "${_r5_bin}/arm-xilinx-eabi-ar" CACHE FILEPATH "ARM R5 archiver")
set(CMAKE_RANLIB "${_r5_bin}/arm-xilinx-eabi-ranlib" CACHE FILEPATH "ARM R5 ranlib")
set(CMAKE_OBJCOPY "${_r5_bin}/arm-xilinx-eabi-objcopy" CACHE FILEPATH "ARM R5 objcopy")
set(CMAKE_SIZE "${_r5_bin}/arm-xilinx-eabi-size" CACHE FILEPATH "ARM R5 size")

set(CMAKE_SYSROOT "${_r5_sysroot}")

set(_r5_cpu_flags
    "-mcpu=cortex-r5 -march=armv7-r+idiv -mfpu=vfpv3-d16 -mfloat-abi=softfp -DARMR5 -D_TIME_BITS=64 -D_FILE_OFFSET_BITS=64"
)
set(CMAKE_C_FLAGS_INIT "${_r5_cpu_flags}")
set(CMAKE_CXX_FLAGS_INIT "${_r5_cpu_flags}")

set(CMAKE_FIND_ROOT_PATH "${_r5_sysroot}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
