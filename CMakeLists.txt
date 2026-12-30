# SPDX-License-Identifier: LicenseRef-Proprietary
cmake_minimum_required(VERSION 3.25)

set(HSM_TARGET_DOMAIN "HOST" CACHE STRING "Target build domain: HOST, APU, or RPU")
set_property(CACHE HSM_TARGET_DOMAIN PROPERTY STRINGS HOST APU RPU)

project(pqc_hsm VERSION 0.1.0 LANGUAGES C)

if(NOT HSM_TARGET_DOMAIN STREQUAL "RPU" OR CMAKE_CXX_COMPILER)
    enable_language(CXX)
endif()

include(cmake/hardening.cmake)

add_subdirectory(common)

if(HSM_TARGET_DOMAIN STREQUAL "HOST")
    add_subdirectory(host)
    enable_testing()
    add_subdirectory(tests)
elseif(HSM_TARGET_DOMAIN STREQUAL "APU")
    add_subdirectory(apu)
elseif(HSM_TARGET_DOMAIN STREQUAL "RPU")
    add_subdirectory(firmware/rpu)
else()
    message(FATAL_ERROR "Unsupported HSM_TARGET_DOMAIN='${HSM_TARGET_DOMAIN}' (expected HOST, APU, or RPU)")
endif()
